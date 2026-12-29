import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/posthog.dart';
import 'plus_entitlement.dart';
import 'plus_gateway.dart';
import 'plus_store.dart';

/// What just happened, in the player's words rather than the store's.
///
/// One notice at a time, and [none] means "nothing to say", which is different
/// from every one of these.
enum PlusNotice {
  none,
  purchased,
  alreadyOwned,
  cancelled,
  pending,
  restored,
  nothingToRestore,

  /// Plus is on, but this device could not save it. The purchase stays open at
  /// the store, and Restore tries again.
  notSaved,

  /// The store does not list Plus for the account signed in now, which proves
  /// nothing. Plus stays.
  notListed,
  revoked,
  unavailable,
  failed,
}

/// Everything a surface needs to draw Plus. Immutable, so a widget can compare
/// two of these and know whether to repaint.
@immutable
class PlusState {
  const PlusState({
    this.entitlement = const PlusEntitlement.free(),
    this.saved = true,
    this.busy = false,
    this.notice = PlusNotice.none,
    this.price,
    this.storeReachable = true,
  });

  final PlusEntitlement entitlement;

  /// False when the store confirmed Plus but the row is not on disk. The player
  /// paid, so Plus is on; it lasts until the app closes, and the sheet says so
  /// next to a Restore button.
  final bool saved;

  /// A store call is in flight. The buttons are off, not disabled-looking.
  final bool busy;

  final PlusNotice notice;

  /// The localised price the store quoted, or null when it could not be read.
  final String? price;

  /// False once the store has said it is not there (a desktop build). The sheet
  /// then says where Plus is sold instead of showing a button that cannot work.
  final bool storeReachable;

  bool get ownsPlus => entitlement.ownsPlus;

  PlusState copyWith({
    PlusEntitlement? entitlement,
    bool? saved,
    bool? busy,
    PlusNotice? notice,
    String? price,
    bool? storeReachable,
  }) =>
      PlusState(
        entitlement: entitlement ?? this.entitlement,
        saved: saved ?? this.saved,
        busy: busy ?? this.busy,
        notice: notice ?? this.notice,
        price: price ?? this.price,
        storeReachable: storeReachable ?? this.storeReachable,
      );

  @override
  bool operator ==(Object other) =>
      other is PlusState &&
      other.entitlement == entitlement &&
      other.saved == saved &&
      other.busy == busy &&
      other.notice == notice &&
      other.price == price &&
      other.storeReachable == storeReachable;

  @override
  int get hashCode =>
      Object.hash(entitlement, saved, busy, notice, price, storeReachable);
}

/// Buys Plus, restores it, and takes it back when the store says it is gone.
///
/// The whole purchase story is this class: a paywall or a settings row asks for
/// an action and reads the state, and never decides for itself what an answer
/// from the store means. It has no widgets and no Riverpod in it, so every path
/// — bought, cancelled, restored, refunded — is tested without a store login.
///
/// Three rules hold it together:
///
/// 1. **Save, then finish.** A purchase is finished with the store only after
///    the row is written and read back ([_grant]). Until then it stays open.
/// 2. **One question at a time.** Buy, restore and the launch check share one
///    queue ([_oneAtATime]), so no answer is judged against another's state.
/// 3. **Only proof takes Plus away.** [RestoreAnswer.revoked] is the single
///    answer that does, and not when a purchase arrived in the meantime.
class PlusController {
  PlusController({
    required PlusStore store,
    required PlusGateway Function() gateway,
    DateTime Function()? now,
  })  : _store = store,
        _gateway = gateway,
        _now = now ?? DateTime.now {
    _state = PlusState(entitlement: _store.read());
  }

  final PlusStore _store;
  final PlusGateway Function() _gateway;
  final DateTime Function() _now;

  PlusGateway? _storeConnection;
  StreamSubscription<PurchaseEvent>? _events;
  late PlusState _state;

  /// The player pressed Buy or Restore and has no answer yet.
  bool _asked = false;

  /// The tail of the store queue, and of the queue that writes the row. They
  /// are two because a purchase can arrive on the stream during a buy, and must
  /// be saved without waiting for that buy to end.
  Future<void> _storeQueue = Future<void>.value();
  Future<void> _rowQueue = Future<void>.value();

  /// Purchases the store handed over and still holds open.
  final Set<PurchaseEvent> _unfinished = <PurchaseEvent>{};

  /// How often the store has confirmed Plus in this session. A refund answer
  /// that was asked for before the latest confirmation is out of date.
  int _confirmations = 0;

  /// The store holds an order it has not been paid for, so a second buy must
  /// not start on top of it.
  bool _orderPending = false;

  PlusState get state => _state;

  /// Called on every change, including one that arrives from the store while no
  /// screen asked for anything.
  void Function(PlusState state)? onChanged;

  void _set(PlusState next) {
    if (next == _state) return;
    _state = next;
    onChanged?.call(next);
  }

  static Future<T> _after<T>(Future<void> tail, Future<T> Function() work) =>
      tail.then((_) => work());

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final Future<T> turn = _after(_storeQueue, work);
    _storeQueue = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  Future<T> _onRow<T>(Future<T> Function() work) {
    final Future<T> turn = _after(_rowQueue, work);
    _rowQueue = turn.then<void>((_) {}, onError: (Object _) {});
    return turn;
  }

  /// Starts listening, and asks the store what this account owns.
  ///
  /// Runs once, after the first frame, so it can never slow the first card
  /// down. Neither store shows a dialog for it: Play answers from its own list
  /// and StoreKit 2 from the entitlements on the device.
  ///
  /// The subscription comes first and happens whether or not this device owns
  /// Plus: a purchase that completed while the app was closed (an Ask to Buy
  /// approval, an interrupted payment, a promo code) is delivered on the
  /// store's stream without the player tapping anything. It is kept for the
  /// app's lifetime and cancelled in [dispose].
  Future<void> start() async {
    _listen();
    await Future.wait(<Future<void>>[verifyOnLaunch(), ensurePrice()]);
  }

  void _listen() {
    if (_events != null) return;
    final PlusGateway gateway = _connection();
    _events = gateway.events.listen(
      (PurchaseEvent event) => unawaited(_onEvent(event)),
      onError: (Object error) {
        // The stream itself failed, not a purchase. Nothing changes: the local
        // row stands, and the next buy, restore or launch check retries.
        debugPrint('Purchase events error: $error');
      },
    );
  }

  /// One purchase update, as it arrives: no button started it, and none is
  /// needed.
  Future<void> _onEvent(PurchaseEvent event) async {
    switch (event.status) {
      case PurchaseEventStatus.purchased:
      case PurchaseEventStatus.restored:
        // Remembered before the save, so that whichever save works first, this
        // one or a later Restore, is the one that finishes it.
        if (event.pendingComplete) _unfinished.add(event);
        await _grant(
          event.status == PurchaseEventStatus.purchased
              ? PlusNotice.purchased
              : PlusNotice.restored,
        );
      case PurchaseEventStatus.pending:
        _orderPending = true;
        _tell(PlusNotice.pending);
      case PurchaseEventStatus.canceled:
        // An open buy gets the same answer and says it, once.
        _orderPending = false;
        if (!_asked) _tell(PlusNotice.cancelled);
      case PurchaseEventStatus.error:
        // A failed transaction holds no purchase, so it is finished whatever
        // happens next: left open, it blocks every later one.
        _orderPending = false;
        if (event.pendingComplete) await _connection().completePurchase(event);
        if (_asked) return;
        if (event.alreadyOwned) {
          _tell(
            await _oneAtATime(
              () => _checkAfterFailure(PlusNotice.alreadyOwned),
            ),
          );
        } else {
          _tell(PlusNotice.failed);
        }
      case PurchaseEventStatus.revoked:
        // One transaction was taken back. The account can still own Plus
        // through another one, so the whole account is asked.
        final RestoreAnswer answer = await _oneAtATime(_check);
        final bool settled = answer == RestoreAnswer.owned || !_state.ownsPlus;
        if (settled && event.pendingComplete) {
          await _connection().completePurchase(event);
        }
    }
  }

  PlusGateway _connection() => _storeConnection ??= _gateway();

  /// The store's price, read once while the store stays reachable.
  ///
  /// When a later buy hits a transient outage ([PlusState.storeReachable] false
  /// while [PlusState.price] is already cached), asking again re-probes the
  /// store so reopening the sheet brings the buttons back without a restart.
  Future<void> ensurePrice() async {
    if (_state.price != null && _state.storeReachable) return;
    final String? price = await _connection().price();
    if (price == null) {
      _set(_state.copyWith(storeReachable: false));
      return;
    }
    _set(_state.copyWith(price: price, storeReachable: true));
  }

  /// Buys Plus. A second tap while the first is open changes nothing.
  Future<PlusNotice> buy() => _ask(() async {
        // The launch check may have found the purchase while this waited.
        if (_state.ownsPlus && _state.saved) return PlusNotice.alreadyOwned;
        // Paid but not saved, or ordered but not paid: buying again is the one
        // thing that cannot help.
        if (_state.ownsPlus) return _grant(PlusNotice.purchased);
        if (_orderPending) {
          final RestoreAnswer answer = await _check();
          return answer == RestoreAnswer.owned
              ? _ownedNotice(PlusNotice.purchased)
              : PlusNotice.pending;
        }

        postHog.capture(
          'purchase_started',
          <String, Object?>{'product': 'plus'},
        );
        final PurchaseAnswer answer;
        try {
          answer = await _connection().buy();
        } catch (error) {
          debugPrint('Buy failed: $error');
          return _checkAfterFailure(PlusNotice.purchased);
        }
        switch (answer) {
          case PurchaseAnswer.purchased:
            return _grant(PlusNotice.purchased);
          case PurchaseAnswer.alreadyOwned:
            return _checkAfterFailure(PlusNotice.alreadyOwned);
          case PurchaseAnswer.failed:
            return _checkAfterFailure(PlusNotice.purchased);
          case PurchaseAnswer.cancelled:
            return PlusNotice.cancelled;
          case PurchaseAnswer.pending:
            _orderPending = true;
            return PlusNotice.pending;
          case PurchaseAnswer.storeUnavailable:
            _set(_state.copyWith(storeReachable: false));
            return PlusNotice.unavailable;
        }
      });

  /// Asks the store what this account owns, and follows the answer.
  ///
  /// The player presses this when they changed phone or reinstalled, or when
  /// the device could not save the purchase.
  Future<PlusNotice> restore() => _ask(() async {
        // The store already confirmed this one in this session, so saving it
        // needs no connection.
        if (_state.ownsPlus && !_state.saved) {
          return _grant(PlusNotice.restored);
        }
        final bool owned = _state.ownsPlus;
        switch (await _check()) {
          case RestoreAnswer.owned:
            return _ownedNotice(PlusNotice.restored);
          case RestoreAnswer.pending:
            return PlusNotice.pending;
          case RestoreAnswer.revoked:
            if (!owned) return PlusNotice.nothingToRestore;
            // Still owned means the row would not go, or a purchase arrived.
            return _state.ownsPlus ? PlusNotice.failed : PlusNotice.revoked;
          case RestoreAnswer.nothingListed:
            return owned ? PlusNotice.notListed : PlusNotice.nothingToRestore;
          case RestoreAnswer.noAnswer:
            return PlusNotice.failed;
        }
      });

  /// The launch check, for every player and silent.
  ///
  /// It matters most for a player this device believes is free: Play never
  /// sends an unfinished purchase again by itself, it only lists it when asked,
  /// and refunds it after three days. So asking is how a purchase that could
  /// not be saved last time gets here.
  Future<PlusNotice> verifyOnLaunch() => _oneAtATime(() async {
        final bool owned = _state.ownsPlus;
        await _check();
        return owned && !_state.ownsPlus ? PlusNotice.revoked : PlusNotice.none;
      });

  /// Runs what a button asked for, one at a time, and shows how it ended.
  Future<PlusNotice> _ask(Future<PlusNotice> Function() work) async {
    if (_asked) return _state.notice;
    _asked = true;
    _set(_state.copyWith(busy: true, notice: PlusNotice.none));
    PlusNotice notice = PlusNotice.failed;
    try {
      notice = await _oneAtATime(work);
    } catch (error) {
      debugPrint('Plus: $error');
    } finally {
      _asked = false;
      _tell(notice);
    }
    return notice;
  }

  /// Asks the store and applies the answer. Runs inside the store queue only.
  Future<RestoreAnswer> _check() async {
    final int before = _confirmations;
    RestoreAnswer answer;
    try {
      answer = await _connection().restore();
    } catch (error) {
      debugPrint('Restore failed: $error');
      answer = RestoreAnswer.noAnswer;
    }
    switch (answer) {
      case RestoreAnswer.owned:
        await _grant(PlusNotice.restored);
      case RestoreAnswer.revoked:
        await _revoke(confirmationsSeen: before);
      case RestoreAnswer.pending:
        _orderPending = true;
      case RestoreAnswer.nothingListed:
      case RestoreAnswer.noAnswer:
        break;
    }
    return answer;
  }

  /// A buy that ended in an error may still have gone through, or may have
  /// failed because the account owns Plus already. The store's list decides,
  /// never the error.
  Future<PlusNotice> _checkAfterFailure(PlusNotice whenOwned) async {
    switch (await _check()) {
      case RestoreAnswer.owned:
        return _ownedNotice(whenOwned);
      case RestoreAnswer.pending:
        return PlusNotice.pending;
      case RestoreAnswer.nothingListed:
      case RestoreAnswer.revoked:
      case RestoreAnswer.noAnswer:
        return PlusNotice.failed;
    }
  }

  PlusNotice _ownedNotice(PlusNotice whenSaved) =>
      _state.saved ? whenSaved : PlusNotice.notSaved;

  /// Turns Plus on: save the row, read it back, and only then let the store
  /// forget the purchase. The same purchase may come through here many times
  /// (the stream, the answer to the buy, the next launch); it counts once.
  Future<PlusNotice> _grant(PlusNotice notice) => _onRow(() async {
        _confirmations++;
        _orderPending = false;
        final bool hadSaved = _state.ownsPlus && _state.saved;
        final PlusEntitlement entitlement = PlusEntitlement.owned(
          since: _state.entitlement.since ?? _now(),
          verifiedAt: _now(),
        );
        // A failed re-check of a row that is already on disk loses nothing.
        final bool saved = await _store.write(entitlement) || hadSaved;
        final PlusNotice result = saved ? notice : PlusNotice.notSaved;
        if (!hadSaved) _trackGrant(result);
        _set(
          _state.copyWith(
            entitlement: entitlement,
            saved: saved,
            notice: hadSaved ? null : result,
            storeReachable: true,
          ),
        );
        if (saved) unawaited(_finishPurchases());
        return result;
      });

  Future<void> _finishPurchases() async {
    for (final PurchaseEvent event in _unfinished.toList()) {
      _unfinished.remove(event);
      await _connection().completePurchase(event);
    }
  }

  /// Turns Plus off, unless a purchase arrived after the question was asked.
  /// A row that will not go keeps Plus on: showing it as gone now and owned
  /// again tomorrow helps nobody, and the next check tries again.
  Future<void> _revoke({required int confirmationsSeen}) => _onRow(() async {
        if (!_state.ownsPlus || _confirmations != confirmationsSeen) return;
        if (!await _store.clear()) return;
        _set(
          _state.copyWith(
            entitlement: const PlusEntitlement.free(),
            saved: true,
            notice: PlusNotice.revoked,
            storeReachable: true,
          ),
        );
      });

  /// Shows how something ended. The buttons come back only when nothing the
  /// player asked for is still open.
  void _tell(PlusNotice notice) {
    if (notice == PlusNotice.failed ||
        notice == PlusNotice.unavailable ||
        notice == PlusNotice.cancelled) {
      _trackFailure(notice);
    }
    _set(_state.copyWith(busy: _asked, notice: notice));
  }

  /// The sale side of the funnel, sent once: when Plus is first saved.
  void _trackGrant(PlusNotice notice) {
    switch (notice) {
      case PlusNotice.purchased:
        postHog.capture('purchase_completed', <String, Object?>{
          'product': 'plus',
          'result': notice.name,
        });
      case PlusNotice.notSaved:
        _trackFailure(notice);
      default:
        postHog.capture('purchase_restored', <String, Object?>{
          'product': 'plus',
        });
    }
  }

  void _trackFailure(PlusNotice notice) {
    postHog.capture('purchase_failed', <String, Object?>{
      'product': 'plus',
      'result': notice.name,
    });
  }

  /// Forgets what the sheet said last time it was open. Opening the sheet must
  /// not replay a cancel from an hour ago.
  ///
  /// It also lifts the block that a pending order puts on Buy: the player was
  /// told, came back, and may try again, because a parent who declined sends
  /// the app nothing. Neither store charges twice for a one-time product.
  void clearNotice() {
    if (_asked) return;
    _orderPending = false;
    if (_state.notice == PlusNotice.none) return;
    _set(_state.copyWith(notice: PlusNotice.none));
  }

  Future<void> dispose() async {
    await _events?.cancel();
    _events = null;
    // Kept, not forgotten: work that is still running must meet this closed
    // connection and never open a second one that nobody closes.
    await _storeConnection?.dispose();
  }
}
