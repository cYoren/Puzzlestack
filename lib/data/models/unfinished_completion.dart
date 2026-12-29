import 'package:flutter/foundation.dart';

/// One finished game whose rows are not all on disk yet.
///
/// The list of these is saved before any row changes, and an entry leaves it
/// only when its rows are saved. A full disk, a crash or a restart in between
/// therefore delays a finish and never loses it.
///
/// [totalAfter] and [solvesAfter] are the player's total and the game's solve
/// count once this finish is in. Both counters rise by exactly one per finish,
/// so a row that has already reached the number holds this finish, and saving
/// it again would count it twice.
@immutable
class UnfinishedCompletion {
  const UnfinishedCompletion({
    required this.gameId,
    required this.xpAmount,
    required this.assisted,
    required this.elapsed,
    required this.at,
    this.totalAfter,
    this.solvesAfter,
  });

  final String gameId;
  final int xpAmount;
  final bool assisted;
  final Duration? elapsed;

  /// When the player finished, on their own clock. Saved without a time zone,
  /// so a finish keeps its calendar day when it is saved somewhere else.
  final DateTime at;

  final int? totalAfter;
  final int? solvesAfter;

  UnfinishedCompletion withTargets({int? totalAfter, int? solvesAfter}) =>
      UnfinishedCompletion(
        gameId: gameId,
        xpAmount: xpAmount,
        assisted: assisted,
        elapsed: elapsed,
        at: at,
        totalAfter: this.totalAfter ?? totalAfter,
        solvesAfter: this.solvesAfter ?? solvesAfter,
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'game': gameId,
    'xp': xpAmount,
    'assisted': assisted,
    'ms': elapsed?.inMilliseconds,
    'at': DateTime(
      at.year,
      at.month,
      at.day,
      at.hour,
      at.minute,
      at.second,
      at.millisecond,
    ).toIso8601String(),
    'total': totalAfter,
    'solves': solvesAfter,
  };

  /// Null when [raw] is not an entry this app wrote.
  static UnfinishedCompletion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? game = raw['game'];
    final Object? xp = raw['xp'];
    final Object? assisted = raw['assisted'];
    final Object? ms = raw['ms'];
    final Object? at = raw['at'];
    final Object? total = raw['total'];
    final Object? solves = raw['solves'];
    final DateTime? day = at is String ? DateTime.tryParse(at) : null;
    if (game is! String ||
        game.isEmpty ||
        xp is! int ||
        xp < 0 ||
        assisted is! bool ||
        ms is! int? ||
        (ms ?? 1) <= 0 ||
        day == null ||
        total is! int? ||
        (total ?? 1) <= 0 ||
        solves is! int? ||
        (solves ?? 1) <= 0) {
      return null;
    }
    return UnfinishedCompletion(
      gameId: game,
      xpAmount: xp,
      assisted: assisted,
      elapsed: ms == null ? null : Duration(milliseconds: ms),
      at: day,
      totalAfter: total,
      solvesAfter: solves,
    );
  }
}
