import 'dart:async';

import 'package:flutter/foundation.dart';

import 'pick_ledger.dart';

/// Why a pick was allowed. The reason is kept because "free" and "spent a pick"
/// are different things to say, and because a test should be able to tell which
/// rule let the player in.
enum PickReason {
  /// The first time this game has ever been opened. Never counted.
  firstPlay,

  /// One of today's free picks.
  freeAllowance,

  /// Plus: there is no count.
  plus,
}

/// The answer to "may I open this game?".
///
/// A sealed pair rather than a bool, because a bool here would make "allowed"
/// and "out of picks" the same field with two meanings, and the sheet needs the
/// count to say something true.
@immutable
sealed class PickDecision {
  const PickDecision();
}

final class PickAllowed extends PickDecision {
  const PickAllowed(this.reason);

  final PickReason reason;

  @override
  bool operator ==(Object other) =>
      other is PickAllowed && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'PickAllowed(${reason.name})';
}

final class PickRefused extends PickDecision {
  const PickRefused({required this.usedToday, required this.freePerDay});

  /// Picks spent today. Always at least [freePerDay] here: a refusal cannot
  /// happen while the free allowance is left, which is the invariant the tests
  /// hold it to.
  final int usedToday;

  final int freePerDay;

  @override
  bool operator ==(Object other) =>
      other is PickRefused &&
      other.usedToday == usedToday &&
      other.freePerDay == freePerDay;

  @override
  int get hashCode => Object.hash(usedToday, freePerDay);

  @override
  String toString() => 'PickRefused($usedToday/$freePerDay)';
}

/// The rule, in one place.
///
/// Order matters and is the spec in docs/FEED.md: the first play of a game is
/// always free, Plus has no count, and only then does a pick cost one of three.
class PickGate {
  PickGate({
    required PickLedger ledger,
    required bool Function() hasPlus,
  })  : _ledger = ledger,
        _hasPlus = hasPlus;

  final PickLedger _ledger;
  final bool Function() _hasPlus;

  /// Asks to open [gameId], and charges for it in the same step.
  ///
  /// This is the only call that lets a board open. It looks at Plus, today's
  /// count and the first play at the moment it is called, and the count changes
  /// before anything else can run, so two openings can never both take the last
  /// pick. The answer is for this one opening of this one game: a caller that
  /// waits, or opens another game, asks again.
  ///
  /// It does not wait for the disk. Waiting would let the screen close between
  /// the charge and the opening, and the pick would be paid for and not played.
  Future<PickDecision> request(String gameId) async {
    final PickDecision decision = _decide(gameId);
    if (decision is PickAllowed) {
      switch (decision.reason) {
        case PickReason.firstPlay:
          unawaited(_ledger.markOpened(gameId));
        case PickReason.freeAllowance:
          unawaited(_ledger.spend());
        case PickReason.plus:
          break;
      }
    }
    return decision;
  }

  /// What [request] would answer right now. Charges nothing and promises
  /// nothing: it is for a surface that wants to show the Plus sheet before it
  /// asks about sizes and rules, and that calls [request] when the board opens.
  Future<PickDecision> preview(String gameId) async => _decide(gameId);

  /// Synchronous on purpose, see [request].
  PickDecision _decide(String gameId) {
    if (!_ledger.hasOpened(gameId)) {
      return const PickAllowed(PickReason.firstPlay);
    }
    if (_hasPlus()) {
      return const PickAllowed(PickReason.plus);
    }
    final PickDay day = _ledger.today();
    if (!day.exhausted) {
      return const PickAllowed(PickReason.freeAllowance);
    }
    return PickRefused(usedToday: day.used, freePerDay: freePicksPerDay);
  }
}
