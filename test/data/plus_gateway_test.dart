import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
// The platform interface of the plugin the app already depends on: only the
// type of `getPlatformAddition` comes from here, nothing the app ships.
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:puzzle/data/purchase/in_app_purchase_gateway.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';

/// The store SDK itself, faked.
///
/// The controller is tested against a scripted `PlusGateway`; this file tests
/// the other half — the real `InAppPurchaseGateway`, against a fake
/// `InAppPurchase`. The wiring that cannot be left to reading code lives here:
/// when the purchase stream is subscribed, what each kind of update becomes,
/// what completing a delivered purchase does, and what a silent or failing
/// restore is allowed to conclude.
class _FakeIap implements InAppPurchase {
  final StreamController<List<PurchaseDetails>> _purchases =
      StreamController<List<PurchaseDetails>>.broadcast();

  /// What the store was told it can forget, in the order it was told.
  final List<PurchaseDetails> completed = [];

  bool available = true;
  Object? restoreError;

  /// How many times the store was asked for product details, and what it
  /// answers. A throw here is a store that could not be reached.
  int productQueries = 0;
  int buyCalls = 0;
  bool buyStarted = true;
  Object? productError;
  List<ProductDetails> products = const <ProductDetails>[];

  /// A purchase the store delivers, with no button pressed by anyone.
  void deliver(List<PurchaseDetails> purchases) => _purchases.add(purchases);

  /// The purchase stream itself dies (a store process crash, a channel error).
  void failStream(Object error) => _purchases.addError(error);

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _purchases.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
      Set<String> identifiers) async {
    productQueries++;
    final Object? error = productError;
    if (error != null) throw error;
    return ProductDetailsResponse(
      productDetails: products,
      notFoundIDs: <String>[plusProductId],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyCalls++;
    if (buyHangs) return Completer<bool>().future;
    return buyStarted;
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    final List<PurchaseDetails>? listed = restoreList;
    if (listed != null) deliver(listed);
    if (restoreHangs) return Completer<void>().future;
    final Object? error = restoreError;
    if (error != null) throw error;
  }

  /// What the store lists as soon as it is asked, before the call returns.
  List<PurchaseDetails>? restoreList;
  bool restoreHangs = false;
  bool buyHangs = false;

  @override
  T getPlatformAddition<T extends InAppPurchasePlatformAddition?>() =>
      throw UnimplementedError();

  @override
  Future<String> countryCode() => throw UnimplementedError();
}

/// One purchase the store would report for the Plus product.
PurchaseDetails _purchase(
  PurchaseStatus status, {
  bool pendingComplete = false,
  String id = plusProductId,
  IAPError? error,
}) {
  final PurchaseDetails details = PurchaseDetails(
    productID: id,
    verificationData: PurchaseVerificationData(
      localVerificationData: '',
      serverVerificationData: '',
      source: 'test',
    ),
    transactionDate: '0',
    status: status,
  )
    ..pendingCompletePurchase = pendingComplete
    ..error = error;
  return details;
}

void main() {
  late _FakeIap iap;
  late List<StoreRecord> history;
  Object? historyError;

  setUp(() {
    iap = _FakeIap();
    history = <StoreRecord>[];
    historyError = null;
  });

  tearDown(() async {
    await iap._purchases.close();
  });

  InAppPurchaseGateway gateway(
          {Duration settle = const Duration(seconds: 2)}) =>
      InAppPurchaseGateway(
        purchases: iap,
        restoreSettle: settle,
        storeTimeout: const Duration(milliseconds: 200),
        buyWindow: const Duration(milliseconds: 400),
        history: () async {
          final Object? error = historyError;
          if (error != null) throw error;
          return history;
        },
      );

  Future<List<PurchaseEvent>> collect(InAppPurchaseGateway g) async {
    final List<PurchaseEvent> received = <PurchaseEvent>[];
    final StreamSubscription<PurchaseEvent> subscription =
        g.events.listen(received.add);
    addTearDown(subscription.cancel);
    await Future<void>.delayed(Duration.zero);
    return received;
  }

  test('the purchase stream is subscribed from construction', () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    // No buy was started and no restore was asked: an Ask to Buy approval, an
    // interrupted payment or a promo code redeemed while the app was closed is
    // delivered exactly like this.
    iap.deliver([
      _purchase(PurchaseStatus.purchased, pendingComplete: true),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1),
        reason: 'a purchase with no buy or restore open must still arrive');
    expect(received.single.status, PurchaseEventStatus.purchased);
    expect(received.single.pendingComplete, isTrue);

    // The store is told it can forget the transaction once, and only by the
    // event it is waiting on.
    await g.completePurchase(received.single);
    expect(iap.completed, hasLength(1));
    await g.completePurchase(received.single);
    expect(iap.completed, hasLength(1),
        reason: 'a transaction already completed is not completed twice');
  });

  test('a purchase the store is still processing is reported as pending',
      () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    iap.deliver([_purchase(PurchaseStatus.pending)]);
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.single.status, PurchaseEventStatus.pending);
    expect(received.single.pendingComplete, isFalse,
        reason: 'a pending purchase is not completed; the store is not done');
  });

  test('a cancelled update is reported, not swallowed', () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    iap.deliver([_purchase(PurchaseStatus.canceled)]);
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.single.status, PurchaseEventStatus.canceled);
  });

  test('an error that says the account already owns it is not a failure',
      () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    iap.deliver([
      _purchase(
        PurchaseStatus.error,
        pendingComplete: true,
        error: IAPError(
          source: 'test',
          code: 'itemAlreadyOwned',
          message: 'You already own this item',
        ),
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.single.status, PurchaseEventStatus.error);
    expect(received.single.alreadyOwned, isTrue);
    expect(received.single.pendingComplete, isTrue);
  });

  test('a purchase for another product is not Plus news', () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    iap.deliver([
      _purchase(PurchaseStatus.purchased, id: 'some_other_product'),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(received, isEmpty);
  });

  test('dispose stops the subscription and closes the door', () async {
    final InAppPurchaseGateway g = gateway();
    final List<PurchaseEvent> received = await collect(g);
    await g.dispose();

    iap.deliver([
      _purchase(PurchaseStatus.purchased, pendingComplete: true),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(received, isEmpty);
  });

  group('restore', () {
    test('a receipt delivered during the window answers owned', () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 200));
      addTearDown(g.dispose);

      final Future<RestoreAnswer> answer = g.restore();
      await Future<void>.delayed(Duration.zero);
      iap.deliver([_purchase(PurchaseStatus.restored, pendingComplete: true)]);

      expect(await answer, RestoreAnswer.owned);
    });

    test('a store that answers nothing is no answer, never "nothing owned"',
        () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 50));
      addTearDown(g.dispose);

      expect(await g.restore(), RestoreAnswer.noAnswer,
          reason: 'silence is not the store confirming the account owns '
              'nothing; only an explicit answer may take Plus away');
    });

    test('a restore whose stream errors is no answer, never "nothing owned"',
        () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 200));
      addTearDown(g.dispose);

      final Future<RestoreAnswer> answer = g.restore();
      await Future<void>.delayed(Duration.zero);
      iap.failStream(Exception('the store died mid-restore'));

      expect(await answer, RestoreAnswer.noAnswer);
    });

    test('a restore the store call itself throws for is no answer', () async {
      iap.restoreError = Exception('no connection');
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);

      expect(await g.restore(), RestoreAnswer.noAnswer);
    });

    test('an empty list is "not listed", which is not a refund',
        () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 200));
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);

      final Future<RestoreAnswer> answer = g.restore();
      await Future<void>.delayed(Duration.zero);
      // What every store sends when a restore finished and the account owns
      // nothing: StoreKit's empty end-of-restore list, StoreKit 2's empty
      // entitlements, Play's empty ownership query.
      iap.deliver(const <PurchaseDetails>[]);

      expect(await answer, RestoreAnswer.nothingListed,
          reason: 'another account, a signed-out one and a cleared cache all '
              'answer exactly this');
      expect(received, isEmpty,
          reason: 'the empty list is an answer to a restore, not a purchase');
    });

    test('an empty list with no restore open changes nothing', () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 50));
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);

      iap.deliver(const <PurchaseDetails>[]);
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
      expect(await g.restore(), RestoreAnswer.noAnswer,
          reason: 'a list that arrived on its own is not this restore\'s '
              'answer');
    });

    test('a store that is not there is no answer, and asks nothing', () async {
      iap.available = false;
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);

      expect(await g.restore(), RestoreAnswer.noAnswer);
      expect(iap.completed, isEmpty);
    });
  });

  group('product details', () {
    test('a lookup that failed is asked again instead of remembered', () async {
      iap.productError = Exception('no connection');
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);

      expect(await g.price(), isNull);
      expect(iap.productQueries, 1);

      // The connection came back: the next price reads the store, without the
      // app being restarted.
      iap.productError = null;
      iap.products = <ProductDetails>[
        ProductDetails(
          id: plusProductId,
          title: 'Puzzlestack Plus',
          description: 'One purchase',
          price: 'R\$ 29,90',
          rawPrice: 29.9,
          currencyCode: 'BRL',
        ),
      ];

      expect(await g.price(), 'R\$ 29,90');
      expect(iap.productQueries, 2);
    });

    test('a product the store did answer is kept', () async {
      iap.products = <ProductDetails>[
        ProductDetails(
          id: plusProductId,
          title: 'Puzzlestack Plus',
          description: 'One purchase',
          price: 'R\$ 29,90',
          rawPrice: 29.9,
          currencyCode: 'BRL',
        ),
      ];
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);

      expect(await g.price(), 'R\$ 29,90');
      expect(await g.price(), 'R\$ 29,90');
      expect(iap.productQueries, 1, reason: 'the store is asked once');
    });

    test('a pending purchase ends the buy, and arrives by itself later',
        () async {
      iap.products = <ProductDetails>[_plus];
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);

      final Future<PurchaseAnswer> first = g.buy();
      await pumpEventQueue();
      final Future<PurchaseAnswer> second = g.buy();
      await pumpEventQueue();
      expect(iap.buyCalls, 1, reason: 'a second buy joins the open one');
      expect(await g.restore(), RestoreAnswer.noAnswer);

      iap.deliver([_purchase(PurchaseStatus.pending)]);
      expect(await first, PurchaseAnswer.pending);
      expect(await second, PurchaseAnswer.pending);

      iap.deliver([_purchase(PurchaseStatus.purchased, pendingComplete: true)]);
      await pumpEventQueue();
      expect(received.last.status, PurchaseEventStatus.purchased);
    });
  });

  group('a product id the store left out', () {
    test('grants nothing, and does not leave the buy hanging', () async {
      iap.products = <ProductDetails>[_plus];
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);

      final Future<PurchaseAnswer> buying = g.buy();
      await pumpEventQueue();
      // Play answers OK with no purchase in it: the plugin turns that into
      // "purchased" with an empty product id.
      iap.deliver([_purchase(PurchaseStatus.purchased, id: '')]);

      expect(await buying, PurchaseAnswer.failed);
      iap.deliver([_purchase(PurchaseStatus.restored, id: '')]);
      await pumpEventQueue();
      expect(received, isEmpty);
    });

    test('does not answer a restore', () async {
      final InAppPurchaseGateway g =
          gateway(settle: const Duration(milliseconds: 50));
      addTearDown(g.dispose);
      iap.restoreList = [_purchase(PurchaseStatus.restored, id: '')];
      expect(await g.restore(), RestoreAnswer.noAnswer);
    });

    test('still answers the buy when it is a cancel', () async {
      iap.products = <ProductDetails>[_plus];
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final Future<PurchaseAnswer> buying = g.buy();
      await pumpEventQueue();
      iap.deliver([_purchase(PurchaseStatus.canceled, id: '')]);
      expect(await buying, PurchaseAnswer.cancelled);
    });
  });

  test('Play\'s own "already owned" is recognised', () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);
    iap.deliver([
      _purchase(
        PurchaseStatus.error,
        id: '',
        error: IAPError(
          source: 'google_play',
          code: 'purchase_error',
          message: BillingResponse.itemAlreadyOwned.toString(),
        ),
      ),
    ]);
    await pumpEventQueue();
    expect(received.single.alreadyOwned, isTrue);
  });

  group('Google Play', () {
    PurchaseDetails listed(PurchaseStateWrapper state) =>
        GooglePlayPurchaseDetails.fromPurchase(
          PurchaseWrapper(
            orderId: 'GPA.1',
            packageName: 'com.medhub.puzzlestack',
            purchaseTime: 0,
            purchaseToken: 'token',
            signature: '',
            products: const <String>[plusProductId],
            isAutoRenewing: false,
            originalJson: '{}',
            isAcknowledged: false,
            purchaseState: state,
          ),
        ).single
          // What the plugin does to every purchase in an ownership list.
          ..status = PurchaseStatus.restored;

    test('a listed purchase that is not paid yet is pending, not owned',
        () async {
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);
      iap.restoreList = [listed(PurchaseStateWrapper.pending)];

      expect(await g.restore(), RestoreAnswer.pending);
      expect(received.single.status, PurchaseEventStatus.pending);
    });

    test('a listed purchase that is paid is owned, and still to be finished',
        () async {
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);
      iap.restoreList = [listed(PurchaseStateWrapper.purchased)];

      expect(await g.restore(), RestoreAnswer.owned);
      expect(received.single.status, PurchaseEventStatus.restored);
      expect(received.single.pendingComplete, isTrue);
    });
  });

  group('the App Store', () {
    PurchaseDetails transaction(String json) => SK2PurchaseDetails(
          productID: plusProductId,
          purchaseID: '1',
          verificationData: PurchaseVerificationData(
            localVerificationData: json,
            serverVerificationData: '',
            source: 'app_store',
          ),
          transactionDate: '0',
          status: PurchaseStatus.purchased,
        );

    test('a refund arrives as "purchased" and must not be read as a sale',
        () async {
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      final List<PurchaseEvent> received = await collect(g);

      iap.deliver([
        transaction('{"productId":"$plusProductId",'
            '"revocationDate":1798000000000,"revocationReason":1}'),
      ]);
      iap.deliver([transaction('{"productId":"$plusProductId"}')]);
      iap.deliver([transaction('not json')]);
      await pumpEventQueue();

      expect(
        received.map((PurchaseEvent e) => e.status),
        <PurchaseEventStatus>[
          PurchaseEventStatus.revoked,
          PurchaseEventStatus.purchased,
          PurchaseEventStatus.purchased,
        ],
      );
      expect(received.first.pendingComplete, isTrue);
    });

    test('only a history in which every purchase was taken back is a refund',
        () async {
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      iap.restoreList = const <PurchaseDetails>[];

      expect(await g.restore(), RestoreAnswer.nothingListed);

      history = <StoreRecord>[(productId: 'another_app_item', revoked: true)];
      expect(await g.restore(), RestoreAnswer.nothingListed);

      history = <StoreRecord>[
        (productId: plusProductId, revoked: true),
        (productId: plusProductId, revoked: false),
      ];
      expect(await g.restore(), RestoreAnswer.nothingListed);

      history = <StoreRecord>[(productId: plusProductId, revoked: true)];
      expect(await g.restore(), RestoreAnswer.revoked);

      historyError = StateError('no history');
      expect(await g.restore(), RestoreAnswer.nothingListed);
    });

    test('an empty list followed by a failure is no answer at all', () async {
      final InAppPurchaseGateway g = gateway();
      addTearDown(g.dispose);
      history = <StoreRecord>[(productId: plusProductId, revoked: true)];
      iap.restoreList = const <PurchaseDetails>[];
      iap.restoreError = Exception('storekit2_restore_failed');
      expect(await g.restore(), RestoreAnswer.noAnswer);
    });
  });

  test('a store that hangs is no answer, and the next question still works',
      () async {
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    iap.restoreHangs = true;
    expect(await g.restore(), RestoreAnswer.noAnswer);

    iap.restoreHangs = false;
    iap.restoreList = [_purchase(PurchaseStatus.restored)];
    expect(await g.restore(), RestoreAnswer.owned);
  });

  test('a payment sheet that never returns ends as pending, and still grants',
      () async {
    iap.products = <ProductDetails>[_plus];
    iap.buyHangs = true;
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final List<PurchaseEvent> received = await collect(g);

    expect(
      await g.buy().timeout(const Duration(seconds: 5)),
      PurchaseAnswer.pending,
    );

    // The payment went through after all.
    iap.deliver([_purchase(PurchaseStatus.purchased, pendingComplete: true)]);
    await pumpEventQueue();
    expect(received.single.status, PurchaseEventStatus.purchased);

    // And the store can be asked and bought from again.
    iap.restoreList = [_purchase(PurchaseStatus.restored)];
    expect(await g.restore(), RestoreAnswer.owned);
    iap.buyHangs = false;
    iap.buyStarted = false;
    expect(await g.buy(), PurchaseAnswer.failed);
  });

  test('a purchase that arrives while the sheet has not returned is an answer',
      () async {
    iap.products = <ProductDetails>[_plus];
    iap.buyHangs = true;
    final InAppPurchaseGateway g = gateway();
    addTearDown(g.dispose);
    final Future<PurchaseAnswer> buying = g.buy();
    await pumpEventQueue();
    iap.deliver([_purchase(PurchaseStatus.purchased)]);
    expect(await buying, PurchaseAnswer.purchased);
  });
}

final ProductDetails _plus = ProductDetails(
  id: plusProductId,
  title: 'Puzzlestack Plus',
  description: 'One purchase',
  price: 'R\$ 29,90',
  rawPrice: 29.9,
  currencyCode: 'BRL',
);
