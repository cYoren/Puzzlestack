import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../ui/features/feed/deal_order.dart';
import '../game_profiles.dart';
import '../key_value_store.dart';
import '../storage_health.dart';
import '../picks/pick_ledger.dart';

/// Deck Think games whose generators accept a deterministic seed.
const List<String> dailyFiveThinkIds = <String>[
  'sudoku',
  'futoshiki',
  'lights_out',
  'signpost',
  'skyscrapers',
  'dominosa',
  'cube',
  'twiddle',
  'minesweeper',
];

/// Deck Word games whose generators accept a deterministic seed (English pool).
const List<String> dailyFiveWordIds = <String>[
  'find_word',
  'word_scramble',
  'word_search',
];

/// Deck Snap games whose generators accept a deterministic seed.
const List<String> dailyFiveSnapIds = <String>[
  'schulte_table',
  'color_match',
];

/// Fixed five-card Daily Five order (`docs/FEED.md`):
/// `Think, Word, Think, Snap, Think` (Word becomes Think outside English).
List<CardKind> dailyFiveKindsForLocale(String localeCode) {
  final bool english = localeCode.toLowerCase().startsWith('en');
  return <CardKind>[
    CardKind.think,
    english ? CardKind.word : CardKind.think,
    CardKind.think,
    CardKind.snap,
    CardKind.think,
  ];
}

/// Stable 31-bit FNV-1a hash so every platform and Dart version computes the
/// exact same seed for a date string.
int stableSeedHash(String input) {
  int hash = 0x811c9dc5;
  for (int i = 0; i < input.length; i++) {
    hash ^= input.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

/// Deterministic seed for one card of a Daily Five hand.
int dailySeedFor(String dayKey, int slotIndex, String gameId) =>
    stableSeedHash('daily5:$dayKey:$slotIndex:$gameId');

/// Deterministic five-card Daily Five hand for [dayKey] (`YYYY-MM-DD`).
///
/// Every player on the same date and language receives the exact same five
/// games in the exact same order, with no repeated game or adjacent family.
List<String> dailyFiveForDate(
  String dayKey, {
  String localeCode = 'en',
}) {
  final Random rng = Random(stableSeedHash('hand:$dayKey'));
  final List<CardKind> kinds = dailyFiveKindsForLocale(localeCode);
  final Set<String> used = <String>{};
  final List<String> hand = <String>[];

  for (final CardKind kind in kinds) {
    final List<String> source = switch (kind) {
      CardKind.think => dailyFiveThinkIds,
      CardKind.word => dailyFiveWordIds,
      CardKind.snap => dailyFiveSnapIds,
    };
    final String? prevFamily = hand.isEmpty ? null : dealFamilyOf(hand.last);
    List<String> candidates = <String>[
      for (final String id in source)
        if (deckIds.contains(id) &&
            !used.contains(id) &&
            (prevFamily == null || dealFamilyOf(id) != prevFamily))
          id,
    ];
    if (candidates.isEmpty) {
      candidates = <String>[
        for (final String id in dailyFiveThinkIds)
          if (deckIds.contains(id) && !used.contains(id)) id,
      ];
    }
    final String pick = candidates[rng.nextInt(candidates.length)];
    used.add(pick);
    hand.add(pick);
  }
  return hand;
}

/// One finished slot in a Daily Five hand.
@immutable
class DailySlotResult {
  const DailySlotResult({
    required this.gameId,
    required this.title,
    required this.elapsedMs,
    this.badge,
  });

  final String gameId;
  final String title;
  final int elapsedMs;

  /// Optional score summary such as `'3/6'` for Find Word.
  final String? badge;
}

/// Formats milliseconds as `M:SS` (`0:41`, `4:17`).
String formatDailyDuration(int milliseconds) {
  final int totalSeconds = max(1, (milliseconds / 1000).round());
  final int minutes = totalSeconds ~/ 60;
  final int seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

const List<String> _shortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Walk local calendar dates without assuming each day lasts 24 hours.
/// Use the local date fields directly, without converting the instant to UTC.
String dailyKeyDaysAgo(DateTime today, int days) =>
    pickDayKey(DateTime.utc(today.year, today.month, today.day - days));

/// Formats `2026-11-14` as `14 Nov`.
String formatDailyDateLabel(String dayKey) {
  final DateTime? parsed = DateTime.tryParse(dayKey);
  if (parsed == null) return dayKey;
  return '${parsed.day} ${_shortMonths[parsed.month - 1]}';
}

/// Plain-text share block (`docs/FEED.md` "Daily Five"):
/// ```
/// Puzzlestack 14 Nov
/// Sudoku 0:41 · Find Word 3/6 · Hitori 1:12 · Schulte 0:19 · 2048 1:03
/// Total 4:17
/// ```
String formatDailyFiveShare({
  required String dayKey,
  required List<DailySlotResult> results,
}) {
  final String header = 'Puzzlestack ${formatDailyDateLabel(dayKey)}';
  final String parts = results.map((DailySlotResult r) {
    final String stat = (r.badge != null && r.badge!.isNotEmpty)
        ? r.badge!
        : formatDailyDuration(r.elapsedMs);
    return '${r.title} $stat';
  }).join(' \u00b7 ');
  final int totalMs =
      results.fold<int>(0, (int sum, DailySlotResult r) => sum + r.elapsedMs);
  return '$header\n$parts\nTotal ${formatDailyDuration(totalMs)}';
}

/// Stored progress for one calendar date's Daily Five.
@immutable
class DailyFiveProgress {
  const DailyFiveProgress({
    required this.dayKey,
    this.timesMs = const <int, int>{},
    this.badges = const <int, String>{},
    this.hand,
  });

  final String dayKey;
  final Map<int, int> timesMs;
  final Map<int, String> badges;

  /// The five games dealt for this day, stored once so a language change later
  /// the same day cannot swap the hand under already played slots. Null for
  /// rows written by a released version before the hand was stored.
  final List<String>? hand;

  bool get isComplete => timesMs.length >= 5;

  int get solvedCount => timesMs.length.clamp(0, 5);

  int get totalMs => timesMs.values.fold<int>(0, (int sum, int ms) => sum + ms);

  DailyFiveProgress copyWith({
    Map<int, int>? timesMs,
    Map<int, String>? badges,
    List<String>? hand,
  }) =>
      DailyFiveProgress(
        dayKey: dayKey,
        timesMs: timesMs ?? this.timesMs,
        badges: badges ?? this.badges,
        hand: hand ?? this.hand,
      );

  DailyFiveProgress recordSlot(
    int slot, {
    required int elapsedMs,
    String? badge,
  }) {
    if (slot < 0 || slot >= 5) return this;
    // A recorded slot is kept as it is: a replay or a second callback cannot
    // overwrite its time or its badge.
    if (timesMs.containsKey(slot)) return this;
    final Map<int, int> nextTimes = Map<int, int>.from(timesMs)
      ..[slot] = max(1000, elapsedMs);
    final Map<int, String> nextBadges = Map<int, String>.from(badges);
    if (badge != null && badge.isNotEmpty) {
      nextBadges[slot] = badge;
    }
    return copyWith(timesMs: nextTimes, badges: nextBadges);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'day': dayKey,
        'times': <String, int>{
          for (final entry in timesMs.entries) '${entry.key}': entry.value,
        },
        if (badges.isNotEmpty)
          'badges': <String, String>{
            for (final entry in badges.entries) '${entry.key}': entry.value,
          },
        if (hand != null && hand!.length == 5) 'hand': hand,
      };

  static DailyFiveProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? day = raw['day'];
    if (day is! String || day.isEmpty) return null;
    final Map<int, int> times = <int, int>{};
    final Object? rawTimes = raw['times'];
    if (rawTimes is Map) {
      rawTimes.forEach((Object? k, Object? v) {
        final int? slot = int.tryParse('$k');
        if (slot != null && slot >= 0 && slot < 5 && v is int && v > 0) {
          times[slot] = v;
        }
      });
    }
    final Map<int, String> badges = <int, String>{};
    final Object? rawBadges = raw['badges'];
    if (rawBadges is Map) {
      rawBadges.forEach((Object? k, Object? v) {
        final int? slot = int.tryParse('$k');
        if (slot != null &&
            slot >= 0 &&
            slot < 5 &&
            v is String &&
            v.isNotEmpty) {
          badges[slot] = v;
        }
      });
    }
    List<String>? hand;
    final Object? rawHand = raw['hand'];
    if (rawHand is List &&
        rawHand.length == 5 &&
        rawHand.every((Object? id) => id is String && id.isNotEmpty)) {
      hand = rawHand.cast<String>().toList(growable: false);
    }
    return DailyFiveProgress(
      dayKey: day,
      timesMs: times,
      badges: badges,
      hand: hand,
    );
  }
}

class _DailyRead {
  const _DailyRead(this.days, {this.raw});

  final Map<String, DailyFiveProgress> days;
  final Object? raw;

  Object? get damagedRaw => raw;
}

/// Persistence and streak calculation for Daily Five.
///
/// The streak counts days with a finished Daily Five and nothing else
/// (`docs/FEED.md` line 85).
class DailyFiveStore {
  DailyFiveStore(this._store);

  static const String storageKey = 'daily_five_days';
  static final RegExp _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final KeyValueStore _store;
  final Map<String, List<String>> _sessionHands = <String, List<String>>{};
  Future<void>? _writes;

  Future<T> _serialize<T>(Future<T> Function() work) {
    final Future<void> tail = _writes ?? Future<void>.value();
    final Future<T> turn = tail.then((_) => work());
    late final Future<void> queued;
    queued = turn.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_writes, queued)) _writes = null;
    });
    _writes = queued;
    return turn;
  }

  String _nextDamagedKey() {
    const String base = '${storageKey}_damaged';
    if (_store.read(base) == null) return base;
    return '${base}_${DateTime.now().microsecondsSinceEpoch}';
  }

  Future<bool> _quarantine(Object? raw) async {
    if (raw == null) return true;
    try {
      return await _store.write(_nextDamagedKey(), raw);
    } catch (_) {
      return false;
    }
  }

  _DailyRead _readDetailed() {
    final Object? raw = _store.read(storageKey);
    if (raw == null) {
      return const _DailyRead(<String, DailyFiveProgress>{});
    }
    if (raw is! Map) {
      return _DailyRead(const <String, DailyFiveProgress>{}, raw: raw);
    }
    bool damaged = false;
    final Map<String, DailyFiveProgress> out = <String, DailyFiveProgress>{};
    raw.forEach((Object? k, Object? v) {
      if (k is! String || !_dayPattern.hasMatch(k)) {
        damaged = true;
        return;
      }
      final DailyFiveProgress? parsed = DailyFiveProgress.fromJson(v);
      if (parsed == null || parsed.dayKey != k) {
        damaged = true;
      } else {
        out[k] = parsed;
      }
    });
    return _DailyRead(out, raw: damaged ? raw : null);
  }

  Map<String, DailyFiveProgress> readAll() {
    final _DailyRead read = _readDetailed();
    if (read.damagedRaw != null) {
      StorageHealth.instance.reportDamaged();
      unawaited(_quarantine(read.damagedRaw));
    }
    return read.days;
  }

  DailyFiveProgress progressFor(String dayKey) =>
      readAll()[dayKey] ?? DailyFiveProgress(dayKey: dayKey);

  /// Today's hand, fixed once per day. A hand already stored for the day, or
  /// shown earlier this session, wins over a fresh calculation from the
  /// current language.
  List<String> handFor(String dayKey, {String localeCode = 'en'}) {
    final List<String>? cached = _sessionHands[dayKey];
    if (cached != null) return cached;
    final List<String>? stored = readAll()[dayKey]?.hand;
    if (stored != null && stored.length == 5) {
      _sessionHands[dayKey] = stored;
      return stored;
    }
    final List<String> computed = dailyFiveForDate(
      dayKey,
      localeCode: localeCode,
    );
    _sessionHands[dayKey] = computed;
    return computed;
  }

  /// Creates the day's hand once and saves it, keeping any recorded slots.
  Future<List<String>> ensureHand(
    String dayKey, {
    required String localeCode,
  }) {
    return _serialize(() async {
    final List<String> hand = handFor(dayKey, localeCode: localeCode);
    if (!_dayPattern.hasMatch(dayKey)) return hand;
    final _DailyRead read = _readDetailed();
    if (read.damagedRaw != null) {
      StorageHealth.instance.reportDamaged();
      final bool kept = await _quarantine(read.damagedRaw);
      if (!kept) return hand;
    }
    final DailyFiveProgress? existing = read.days[dayKey];
    if (existing?.hand != null && existing!.hand!.length == 5) {
      return existing.hand!;
    }
    final DailyFiveProgress updated =
        (existing ?? DailyFiveProgress(dayKey: dayKey)).copyWith(hand: hand);
    final Map<String, DailyFiveProgress> all = Map.of(read.days);
    all[dayKey] = updated;
    await _store.write(storageKey, <String, dynamic>{
      for (final entry in all.entries) entry.key: entry.value.toJson(),
    });
    return hand;
    });
  }

  /// Records one finished slot once. Returns the reloaded progress when it is
  /// durable, or null when nothing was saved. An already recorded slot returns
  /// the stored progress unchanged.
  Future<DailyFiveProgress?> recordSlot({
    required String dayKey,
    required int slot,
    required int elapsedMs,
    String? badge,
    String? localeCode,
    List<String>? hand,
  }) {
    return _serialize(() async {
    if (!_dayPattern.hasMatch(dayKey)) return null;
    if (slot < 0 || slot >= 5) return null;
    if (elapsedMs <= 0) return null;

    final _DailyRead read = _readDetailed();
    if (read.damagedRaw != null) {
      StorageHealth.instance.reportDamaged();
      final bool kept = await _quarantine(read.damagedRaw);
      if (!kept) return null;
    }
    final Map<String, DailyFiveProgress> all = Map.of(read.days);
    final DailyFiveProgress existing =
        all[dayKey] ?? DailyFiveProgress(dayKey: dayKey);
    if (existing.timesMs.containsKey(slot)) return existing;

    final List<String> chosenHand =
        existing.hand ??
        (hand != null && hand.length == 5 ? hand : null) ??
        _sessionHands[dayKey] ??
        dailyFiveForDate(dayKey, localeCode: localeCode ?? 'en');
    final DailyFiveProgress updated = existing
        .copyWith(hand: chosenHand)
        .recordSlot(slot, elapsedMs: elapsedMs, badge: badge);
    all[dayKey] = updated;

    final bool written = await _store.write(storageKey, <String, dynamic>{
      for (final entry in all.entries) entry.key: entry.value.toJson(),
    });
    if (!written) return null;

    final DailyFiveProgress? saved = _readDetailed().days[dayKey];
    if (saved == null ||
        saved.timesMs[slot] != updated.timesMs[slot] ||
        saved.solvedCount < updated.solvedCount) {
      return null;
    }
    _sessionHands[dayKey] = chosenHand;
    return saved;
    });
  }

  /// Consecutive days with a finished Daily Five up to [today].
  ///
  /// If today is not finished yet, an unbroken chain ending yesterday still
  /// stands so the player sees the streak they are extending today; missing a
  /// full calendar day resets it to 0.
  int streakAt(DateTime today) => computeStreak(readAll(), today);

  static int computeStreak(
    Map<String, DailyFiveProgress> all,
    DateTime today,
  ) {
    final int start = (all[pickDayKey(today)]?.isComplete ?? false) ? 0 : 1;
    int count = 0;
    while (all[dailyKeyDaysAgo(today, start + count)]?.isComplete ?? false) {
      count += 1;
    }
    return count;
  }
}
