import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import 'plus_entitlement.dart';
import 'plus_gateway.dart';

/// One line of the store's own purchase history.
typedef StoreRecord = ({String productId, bool revoked});

/// The real store: `in_app_purchase`, one non-consumable.
///
/// The purchase stream is subscribed in the constructor and kept until
/// [dispose], because the store delivers purchases that completed outside the
/// app (an Ask to Buy approved after a restart, an interrupted payment, a
/// promo code) on that stream, and only on it. A purchase is completed through
/// [completePurchase] once the app has saved it, and not before. Nothing leaves
/// the device: the receipt is not sent anywhere, because there is no server to
/// send it to and no DRM to enforce.
class InAppPurchaseGateway implements PlusGateway {
  InAppPurchaseGateway({
    InAppPurchase? purchases,
    Duration restoreSettle = const Duration(seconds: 2),
    Duration storeTimeout = const Duration(seconds: 15),
    Duration buyWindow = const Duration(minutes: 5),
    Future<List<StoreRecord>> Function()? history,
  })  : _iap = purchases ?? InAppPurchase.instance,
        _restoreSettle = restoreSettle,
        _storeTimeout = storeTimeout,
        _buyWindow = buyWindow,
        _history = history ?? _platformHistory {
    _attach();
  }

  final InAppPurchase _iap;

  /// How long a restore waits for the store to hand back a receipt after the
  /// restore call itself has returned. A receipt that does not arrive in time
  /// is not proof of owning nothing; it is no answer, and a retry can still
  /// deliver it.
  final Duration _restoreSettle;

  /// How long any other question may stay unanswered. A store that hangs must
  /// not keep the buttons off for the rest of the session.
  final Duration _storeTimeout;

  /// Everything the store has ever recorded for this account, refunds included.
  final Future<List<StoreRecord>> Function() _history;

  final StreamController<PurchaseEvent> _events =
      StreamController<PurchaseEvent>.broadcast();

  /// Events the store is waiting on a [completePurchase] for, keyed by the
  /// event the app received. Only the event's own instance can complete it.
  final Map<PurchaseEvent, PurchaseDetails> _undelivered =
      <PurchaseEvent, PurchaseDetails>{};

  StreamSubscription<List<PurchaseDetails>>? _subscription;
  Completer<PurchaseAnswer>? _buy;
  Completer<RestoreAnswer>? _restored;
  ProductDetails? _product;
  Future<ProductDetails?>? _looking;

  @override
  Stream<PurchaseEvent> get events => _events.stream;

  /// How long a buy may stay open, payment sheet included, before it is
  /// reported as pending. The store can take minutes when a bank asks for a
  /// step; the app does not block on it.
  final Duration _buyWindow;

  /// Subscribes to the store's purchase stream, once, for the app's lifetime.
  void _attach() {
    _subscription ??= _iap.purchaseStream.listen(
      _onPurchases,
      onError: (Object error) {
        // The stream itself failed, not a purchase. A buy that was open reads
        // as failed; a restore that was open reads as unanswered, which is the
        // one answer that cannot take Plus away.
        debugPrint('Purchase stream error: $error');
        _settleBuy(PurchaseAnswer.failed);
        _settleRestore(RestoreAnswer.noAnswer);
      },
    );
  }

  void _emit(PurchaseEvent event, PurchaseDetails purchase) {
    if (event.pendingComplete) _undelivered[event] = purchase;
    _events.add(event);
  }

  /// Answers the buy that is open, if one is. The app allows one store call at
  /// a time, so at most one of these is ever waiting.
  void _settleBuy(PurchaseAnswer answer) {
    final Completer<PurchaseAnswer>? buy = _buy;
    _buy = null;
    if (buy != null && !buy.isCompleted) buy.complete(answer);
  }

  /// Answers the restore that is open, if one is.
  void _settleRestore(RestoreAnswer answer) {
    final Completer<RestoreAnswer>? restored = _restored;
    _restored = null;
    if (restored != null && !restored.isCompleted) restored.complete(answer);
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    if (purchases.isEmpty) {
      // The end of a restore that found nothing. All it says is that the store
      // does not list the purchase right now; [restore] decides whether there
      // is proof of more than that.
      _settleRestore(RestoreAnswer.nothingListed);
      return;
    }

    for (final PurchaseDetails purchase in purchases) {
      // Play sends cancels and errors without a product id, so an empty id is
      // still read for those: they answer the buy that is open.
      final String id = purchase.productID;
      if (id.isNotEmpty && id != plusProductId) continue;

      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (id != plusProductId) {
            // "Purchased", but not what. Nothing is granted on that; the
            // controller asks the store what the account owns instead.
            _settleBuy(PurchaseAnswer.failed);
          } else if (_isRevoked(purchase)) {
            _emit(
              PurchaseEvent.revoked(
                pendingComplete: purchase.pendingCompletePurchase,
              ),
              purchase,
            );
          } else if (_isUnpaid(purchase)) {
            _reportPending(purchase);
          } else {
            // Report it first; the app delivers it, then completes it through
            // [completePurchase] once the entitlement is written down.
            _emit(
              PurchaseEvent(
                status: purchase.status == PurchaseStatus.purchased
                    ? PurchaseEventStatus.purchased
                    : PurchaseEventStatus.restored,
                pendingComplete: purchase.pendingCompletePurchase,
              ),
              purchase,
            );
            _settleRestore(RestoreAnswer.owned);
            _settleBuy(PurchaseAnswer.purchased);
          }
        case PurchaseStatus.canceled:
          _emit(const PurchaseEvent.canceled(), purchase);
          _settleBuy(PurchaseAnswer.cancelled);
        case PurchaseStatus.pending:
          _reportPending(purchase);
        case PurchaseStatus.error:
          final bool alreadyOwned = _errorSaysAlreadyOwned(purchase.error);
          _emit(
            PurchaseEvent.error(
              pendingComplete: purchase.pendingCompletePurchase,
              alreadyOwned: alreadyOwned,
            ),
            purchase,
          );
          _settleBuy(
            alreadyOwned ? PurchaseAnswer.alreadyOwned : PurchaseAnswer.failed,
          );
      }
    }
  }

  /// The store has the order and is waiting for the money or for a parent.
  /// There is nothing to complete yet, and the buy is over for now: the
  /// purchase arrives on the stream by itself, minutes or days later.
  void _reportPending(PurchaseDetails purchase) {
    _emit(const PurchaseEvent.pending(), purchase);
    _settleRestore(RestoreAnswer.pending);
    _settleBuy(PurchaseAnswer.pending);
  }

  /// The Play plugin calls every purchase in an ownership list "restored",
  /// also one that waits for a cash payment. Only the wrapped state is true.
  bool _isUnpaid(PurchaseDetails purchase) =>
      purchase is GooglePlayPurchaseDetails &&
      purchase.billingClientPurchase.purchaseState !=
          PurchaseStateWrapper.purchased;

  /// StoreKit 2 reports a refund on the same stream, with the same "purchased"
  /// status, as a sale. The signed transaction is what tells them apart.
  bool _isRevoked(PurchaseDetails purchase) =>
      purchase is SK2PurchaseDetails &&
      _hasRevocationDate(purchase.verificationData.localVerificationData);

  static bool _hasRevocationDate(String? transactionJson) {
    if (transactionJson == null || transactionJson.isEmpty) return false;
    try {
      final Object? decoded = jsonDecode(transactionJson);
      return decoded is Map && decoded['revocationDate'] != null;
    } on FormatException {
      return false;
    }
  }

  /// The App Store keeps a signed history on the device. No other store the app
  /// ships on has one that shows refunds, so there it is always empty.
  static Future<List<StoreRecord>> _platformHistory() async {
    final bool appStore = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (!appStore) return const <StoreRecord>[];
    return <StoreRecord>[
      for (final SK2Transaction entry in await SK2Transaction.transactions())
        (
          productId: entry.productId,
          revoked: _hasRevocationDate(entry.jsonRepresentation),
        ),
    ];
  }

  /// Called when the store lists nothing: does its history prove a refund?
  /// Every recorded purchase of Plus must have been taken back. No record, or
  /// one that still stands, proves nothing. See [RestoreAnswer].
  Future<RestoreAnswer> _proofOfRefund() async {
    try {
      final List<StoreRecord> history =
          await _history().timeout(_storeTimeout);
      final Iterable<StoreRecord> plus = history
          .where((StoreRecord entry) => entry.productId == plusProductId);
      return plus.isNotEmpty && plus.every((StoreRecord entry) => entry.revoked)
          ? RestoreAnswer.revoked
          : RestoreAnswer.nothingListed;
    } catch (error) {
      debugPrint('Purchase history failed: $error');
      return RestoreAnswer.nothingListed;
    }
  }

  /// A store error, read once. "You already own this" is not a failure to
  /// charge twice, it is the account telling us the local row may be missing.
  /// Play's own wording is `BillingResponse.itemAlreadyOwned`, in the message.
  bool _errorSaysAlreadyOwned(IAPError? error) {
    final String said =
        '${error?.code ?? ''} ${error?.message ?? ''}'.toLowerCase();
    return said.contains('alreadyowned') || said.contains('already own');
  }

  /// Tells the store this purchase is delivered and it can forget the
  /// transaction. Nothing happens for an event the store was not waiting on.
  /// A call that fails costs the player nothing: the entitlement is saved, and
  /// the next launch check finds the purchase still open and finishes it.
  @override
  Future<void> completePurchase(PurchaseEvent event) async {
    final PurchaseDetails? purchase = _undelivered.remove(event);
    if (purchase == null) return;
    try {
      await _iap.completePurchase(purchase).timeout(_storeTimeout);
    } catch (error) {
      debugPrint('completePurchase failed: $error');
    }
  }

  Future<bool> _available() async {
    try {
      return await _iap.isAvailable().timeout(_storeTimeout);
    } catch (error) {
      // A desktop build has no store. That is not a failure of the app.
      debugPrint('Store unavailable: $error');
      return false;
    }
  }

  /// The product, asked for until the store answers.
  ///
  /// A lookup that failed is not a fact about the product, so it is not
  /// remembered as one: a store that was unreachable when the app started is
  /// asked again the next time a price or a buy is needed, and buying Plus
  /// never needs the app restarted. Only an answer is kept.
  Future<ProductDetails?> _details() {
    final ProductDetails? known = _product;
    if (known != null) return Future<ProductDetails?>.value(known);

    // One lookup in flight at a time: a sheet and a buy can ask at once, and
    // the store should be asked once.
    final Future<ProductDetails?>? running = _looking;
    if (running != null) return running;

    final Future<ProductDetails?> lookup = _lookup();
    _looking = lookup;
    return lookup.whenComplete(() {
      if (identical(_looking, lookup)) _looking = null;
    });
  }

  Future<ProductDetails?> _lookup() async {
    try {
      final ProductDetailsResponse response =
          await _iap.queryProductDetails({plusProductId}).timeout(_storeTimeout);
      _product = response.productDetails.isEmpty
          ? null
          : response.productDetails.first;
    } catch (error) {
      debugPrint('queryProductDetails failed: $error');
      _product = null;
    }
    return _product;
  }

  @override
  Future<String?> price() async {
    if (!await _available()) return null;
    final ProductDetails? details = await _details();
    return details?.price;
  }

  @override
  Future<PurchaseAnswer> buy() async {
    final Completer<PurchaseAnswer>? active = _buy;
    if (active != null && !active.isCompleted) return active.future;

    if (!await _available()) return PurchaseAnswer.storeUnavailable;
    final ProductDetails? details = await _details();
    if (details == null) return PurchaseAnswer.storeUnavailable;

    final Completer<PurchaseAnswer>? startedElsewhere = _buy;
    if (startedElsewhere != null && !startedElsewhere.isCompleted) {
      return startedElsewhere.future;
    }

    final Completer<PurchaseAnswer> answer = Completer<PurchaseAnswer>();
    _buy = answer;
    unawaited(_startBuy(details, answer));

    try {
      return await answer.future.timeout(
        _buyWindow,
        onTimeout: () => PurchaseAnswer.pending,
      );
    } finally {
      if (identical(_buy, answer)) _buy = null;
    }
  }

  /// Opens the store's payment sheet. Not awaited by [buy], which waits for
  /// [answer] and for no longer than [_buyWindow]: StoreKit 2 returns from this
  /// call only when the player closes the sheet, and a store that never returns
  /// must not keep the buttons off for the rest of the session. A purchase that
  /// ends after the window still arrives on the stream.
  Future<void> _startBuy(
    ProductDetails details,
    Completer<PurchaseAnswer> answer,
  ) async {
    bool started = false;
    try {
      started = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
    } catch (error) {
      debugPrint('buyNonConsumable failed: $error');
    }
    if (!started && !answer.isCompleted) {
      answer.complete(PurchaseAnswer.failed);
    }
  }

  @override
  Future<RestoreAnswer> restore() async {
    final Completer<RestoreAnswer>? active = _restored;
    if (active != null && !active.isCompleted) return active.future;
    final Completer<PurchaseAnswer>? buying = _buy;
    if (buying != null && !buying.isCompleted) return RestoreAnswer.noAnswer;

    if (!await _available()) return RestoreAnswer.noAnswer;

    final Completer<RestoreAnswer>? startedElsewhere = _restored;
    if (startedElsewhere != null && !startedElsewhere.isCompleted) {
      return startedElsewhere.future;
    }

    final Completer<RestoreAnswer> settled = Completer<RestoreAnswer>();
    _restored = settled;

    try {
      await _iap.restorePurchases().timeout(_storeTimeout);
    } catch (error) {
      // The store did not finish. Whatever list came before the failure is only
      // believed when it shows the purchase: StoreKit sends an empty list and
      // then fails when it cannot verify a receipt the account does have.
      debugPrint('restorePurchases failed: $error');
      _settleRestore(RestoreAnswer.noAnswer);
      final RestoreAnswer heard = await settled.future;
      return heard == RestoreAnswer.nothingListed
          ? RestoreAnswer.noAnswer
          : heard;
    }

    final RestoreAnswer heard;
    try {
      heard = await settled.future.timeout(_restoreSettle);
    } on TimeoutException {
      // The store finished without a list. Silence is not an answer: the device
      // keeps what it has, and a retry can still deliver the receipt.
      return RestoreAnswer.noAnswer;
    } finally {
      if (identical(_restored, settled)) _restored = null;
    }
    return heard == RestoreAnswer.nothingListed ? _proofOfRefund() : heard;
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _buy = null;
    _restored = null;
    _looking = null;
    _undelivered.clear();
    await _events.close();
  }
}
