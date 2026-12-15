import 'dart:async';

import 'package:flutter/foundation.dart';

/// What the store said when the player asked to buy.
///
/// Six outcomes, because "not purchased" is six different situations and the
/// player is owed the right one: a cancel is not a failure, and a purchase the
/// store is still processing is not a cancel.
enum PurchaseAnswer {
  purchased,
  alreadyOwned,
  cancelled,
  pending,
  storeUnavailable,
  failed,
}

/// What the store said when asked what this account owns.
///
/// [noAnswer] is deliberately **not** [nothingOwned]. A request that failed,
/// a store that never answered, or a receipt that did not arrive in time must
/// never take Plus away from someone who paid; only an explicit answer that
/// lists nothing may revoke.
enum RestoreAnswer { owned, nothingOwned, noAnswer }

/// What one update on the purchase stream is, in the app's words.
enum PurchaseEventStatus { purchased, restored, pending, canceled, error }

/// A purchase the store reported, whether or not anything asked for one.
///
/// This is the whole contract of a purchase update: what happened, whether the
/// store is waiting to be told the purchase was delivered ([pendingComplete]),
/// and — for an error — whether the error was the account saying it already
/// owns this ([alreadyOwned]), which is not a failure at all.
@immutable
class PurchaseEvent {
  const PurchaseEvent({
    required this.status,
    this.pendingComplete = false,
    this.alreadyOwned = false,
  });

  const PurchaseEvent.purchased({bool pendingComplete = false})
      : this(
          status: PurchaseEventStatus.purchased,
          pendingComplete: pendingComplete,
        );

  const PurchaseEvent.restored({bool pendingComplete = false})
      : this(
          status: PurchaseEventStatus.restored,
          pendingComplete: pendingComplete,
        );

  const PurchaseEvent.pending() : this(status: PurchaseEventStatus.pending);

  const PurchaseEvent.canceled() : this(status: PurchaseEventStatus.canceled);

  const PurchaseEvent.error({
    bool pendingComplete = false,
    bool alreadyOwned = false,
  }) : this(
          status: PurchaseEventStatus.error,
          pendingComplete: pendingComplete,
          alreadyOwned: alreadyOwned,
        );

  /// What the store said about this purchase. Every status is handled, so no
  /// update is ever swallowed.
  final PurchaseEventStatus status;

  /// The store cannot forget this purchase until the app says it was delivered.
  /// False when there is nothing to complete (a pending or cancelled update).
  final bool pendingComplete;

  /// Only meaningful with [PurchaseEventStatus.error]: the store's answer was
  /// "this account already owns it", which grants rather than fails.
  final bool alreadyOwned;
}

/// The store, behind an interface.
///
/// This is the only place in the app that talks to a store SDK, and it is the
/// only network the app has. It is an interface so that buy, restore and the
/// revocation path can be tested without a store login, and so that no widget
/// ever decides what a purchase means.
abstract class PlusGateway {
  /// The localised price the store will charge, or null when it could not be
  /// read. Never a hardcoded price: the store owns pricing.
  Future<String?> price();

  Future<PurchaseAnswer> buy();

  Future<RestoreAnswer> restore();

  /// Purchases as they arrive, while the app is running. Subscribed once at
  /// start, and kept for the app's lifetime: a purchase can complete without
  /// anything asking for one (an Ask to Buy approval, an interrupted payment,
  /// a promo code redeemed on another device).
  Stream<PurchaseEvent> get events;

  /// Tells the store the purchase behind [event] was delivered, so it can
  /// forget the transaction. Called whenever the event said the store was
  /// waiting ([PurchaseEvent.pendingComplete]); an uncompleted purchase is
  /// re-sent on every launch and blocks the next one.
  Future<void> completePurchase(PurchaseEvent event);

  Future<void> dispose();
}

/// Some platforms have no store plugin. Keeping that fact behind the
/// same interface lets the app launch and lets a desktop test build render the
/// Plus surfaces without touching an uninitialised platform channel.
class UnavailablePlusGateway implements PlusGateway {
  @override
  Stream<PurchaseEvent> get events => const Stream<PurchaseEvent>.empty();

  @override
  Future<PurchaseAnswer> buy() async => PurchaseAnswer.storeUnavailable;

  @override
  Future<void> completePurchase(PurchaseEvent event) async {}

  @override
  Future<String?> price() async => null;

  @override
  Future<RestoreAnswer> restore() async => RestoreAnswer.noAnswer;

  @override
  Future<void> dispose() async {}
}

/// A store that is not there (a desktop build, a test that does not want one).
///
/// It answers honestly: no price, no purchase, no ownership, and a restore that
/// admits it did not ask.
class NoStoreGateway implements PlusGateway {
  const NoStoreGateway();

  @override
  Stream<PurchaseEvent> get events => const Stream<PurchaseEvent>.empty();

  @override
  Future<void> completePurchase(PurchaseEvent event) async {}

  @override
  Future<String?> price() async => null;

  @override
  Future<PurchaseAnswer> buy() async => PurchaseAnswer.storeUnavailable;

  @override
  Future<RestoreAnswer> restore() async => RestoreAnswer.noAnswer;

  @override
  Future<void> dispose() async {}
}
