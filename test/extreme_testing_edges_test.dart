// Extreme-testing edges, Dec 26 2026 fan-out unit.
//
// Attacks persistence sanitization, XP/level math and one generator's
// uniqueness guarantee with malformed, huge and boundary inputs. Every
// expectation here is an invariant the surrounding code already assumes:
// assisted solves are a subset of solves, a recorded time survives a
// reload, a stored daily count is a valid row, favorites behave as a set,
// xpForLevel rises with level, and a dealt binary board has one answer.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/daily/daily_five.dart';
import 'package:puzzle/data/daily/daily_solves.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/models/user_data.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/repositories/game_stats_repository.dart';
import 'package:puzzle/providers/user_providers.dart';
import 'package:puzzle/ui/features/games/binary_puzzle/binary_puzzle_engine.dart';

void main() {
  group('GameStat sanitization', () {
    test('assisted never exceeds solves after reading a corrupt row', () {
      final stat = GameStat.fromJson({
        'solves': 2,
        'assisted': 10,
        'times': [1000, 2000],
      });
      expect(stat.assisted, lessThanOrEqualTo(stat.solves));
    });

    test('a solve longer than a day survives a reload', () {
      const dayMs = 24 * 60 * 60 * 1000;
      final recorded = const GameStat().record(dayMs * 2);
      final reloaded = GameStat.fromJson(recorded.toJson());
      expect(reloaded.solves, recorded.solves);
      expect(reloaded.times, recorded.times);
      expect(reloaded.bestMs, recorded.bestMs);
    });

    test('huge and malformed rows stay bounded', () {
      final stat = GameStat.fromJson({
        'solves': 1 << 40,
        'assisted': -5,
        'times': [for (var i = 0; i < 5000; i++) i, 'fast', null, -1, 0, 1.5],
      });
      expect(stat.solves, lessThanOrEqualTo(1 << 30));
      expect(stat.assisted, greaterThanOrEqualTo(0));
      expect(stat.times.length, lessThanOrEqualTo(GameStat.maxTimes));
      expect(stat.times.every((t) => t > 0), isTrue);
    });

    test('record caps history and keeps the most recent times', () {
      var stat = const GameStat();
      for (var i = 1; i <= 200; i++) {
        stat = stat.record(i * 1000, assisted: i.isEven);
      }
      expect(stat.solves, 200);
      expect(stat.assisted, 100);
      expect(stat.times.length, GameStat.maxTimes);
      expect(stat.times.last, 200000);
    });
  });

  group('DailySolveLedger', () {
    test('writing a negative count stores a valid row', () async {
      final store = MemoryKeyValueStore();
      final ledger = DailySolveLedger(
        store,
        now: () => DateTime(2026, 12, 26, 23, 59),
      );
      await ledger.writeCount(-5);
      expect(ledger.todayCount(), 0);
      expect(
        DailySolveCount.fromJson(store.read(DailySolveLedger.rowKey)),
        isNotNull,
        reason: 'the stored row must parse back, not read as corrupt',
      );
    });

    test('writing a huge count is clamped like a read is', () async {
      final store = MemoryKeyValueStore();
      final ledger = DailySolveLedger(store, now: () => DateTime(2026, 12, 26));
      await ledger.writeCount(1 << 40);
      expect(ledger.todayCount(), lessThanOrEqualTo(1 << 30));
    });

    test('a row from a future day does not count today', () {
      final store = MemoryKeyValueStore({
        DailySolveLedger.rowKey: {'day': '2026-12-27', 'count': 9},
      });
      final ledger = DailySolveLedger(
        store,
        now: () => DateTime(2026, 12, 26, 12),
      );
      expect(ledger.todayCount(), 0);
    });
  });

  group('PickLedger', () {
    test('a count no version could have written neither resets nor locks', () {
      for (final Object? used in <Object?>[-1, 1 << 40, 1.5, 'x', null]) {
        final store = MemoryKeyValueStore({
          PickLedger.dayKey: {'day': '2026-12-26', 'used': used},
        });
        final ledger = PickLedger(store, now: () => DateTime(2026, 12, 26, 12));
        expect(ledger.today().remaining, 1, reason: 'used: $used');
      }
    });

    test('an overrun of one, which released versions could write, is spent',
        () {
      final store = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': '2026-12-26', 'used': 4},
      });
      final ledger = PickLedger(store, now: () => DateTime(2026, 12, 26, 12));
      expect(ledger.today().exhausted, isTrue);
      expect(ledger.today().remaining, 0);
    });
  });

  group('UserData sanitization', () {
    test('favorites and hidden games behave as sets', () {
      const data = UserData(
        xp: 10,
        level: 1,
        favoriteGameIds: ['akari', 'akari', 'bridges', 'akari'],
        hiddenGameIds: ['cube', 'cube'],
      );
      final clean = data.sanitized();
      expect(clean.favoriteGameIds, ['akari', 'bridges']);
      expect(clean.hiddenGameIds, ['cube']);
    });
  });

  group('XP and level math', () {
    // UserDataNotifier needs a Riverpod ref to build, so exercise the math
    // through a bare instance is not possible; the formulas are mirrored
    // by the provider test below via xpForLevel monotonicity on the
    // notifier class contract. See the provider-level test in this file.
    test('xpForLevel rises strictly with level, cap included', () {
      final notifier = _MathProbe();
      var previous = -1;
      for (var level = 1; level <= 101; level++) {
        final xp = notifier.xpForLevel(level);
        expect(
          xp,
          greaterThan(previous),
          reason:
              'level $level needs $xp xp, previous level needed '
              '$previous',
        );
        previous = xp;
      }
    });

    test('reaching a level threshold grants that level', () {
      final notifier = _MathProbe();
      for (var level = 2; level <= 100; level++) {
        expect(
          notifier.calculateLevel(notifier.xpForLevel(level)),
          greaterThanOrEqualTo(level),
          reason: 'xpForLevel($level) must reach level $level',
        );
      }
    });
  });

  group('Daily Five hand', () {
    test('a year of hands: five distinct games, same hand on re-deal', () {
      var day = DateTime.utc(2026, 1, 1);
      for (var i = 0; i < 365; i++) {
        final key = pickDayKey(day);
        for (final locale in ['en', 'pt', 'de', 'EN-us', '']) {
          final hand = dailyFiveForDate(key, localeCode: locale);
          expect(hand.length, 5, reason: '$key $locale');
          expect(hand.toSet().length, 5, reason: '$key $locale repeats a game');
          expect(dailyFiveForDate(key, localeCode: locale), hand);
        }
        day = day.add(const Duration(days: 1));
      }
    });

    test('day keys walk calendar dates across DST and year edges', () {
      expect(dailyKeyDaysAgo(DateTime(2026, 3, 9), 1), '2026-03-08');
      expect(dailyKeyDaysAgo(DateTime(2027, 1, 1), 1), '2026-12-31');
      expect(dailyKeyDaysAgo(DateTime(2028, 3, 1), 1), '2028-02-29');
      expect(dailyKeyDaysAgo(DateTime(2026, 12, 26), 365), '2025-12-26');
    });
  });

  group('BinaryPuzzleEngine generator', () {
    test('200 seeded 6x6 boards each have exactly one solution', () {
      for (var seed = 0; seed < 200; seed++) {
        final engine = BinaryPuzzleEngine(Random(seed));
        final board = engine.generateBoard(size: 6);
        expect(
          BinaryPuzzleEngine.countSolutions(board.grid, 6, limit: 2),
          1,
          reason: 'seed $seed dealt a board without a unique answer',
        );
        final clues = board.grid.expand((row) => row).whereType<int>().length;
        expect(clues, greaterThan(0));
        expect(clues, lessThan(36));
      }
    });

    test('seeded 8x8 and 10x10 boards have exactly one solution', () {
      for (final size in [8, 10]) {
        for (var seed = 0; seed < 20; seed++) {
          final engine = BinaryPuzzleEngine(Random(1000 + seed));
          final board = engine.generateBoard(size: size);
          expect(
            BinaryPuzzleEngine.countSolutions(board.grid, size, limit: 2),
            1,
            reason: 'size $size seed $seed is not uniquely solvable',
          );
        }
      }
    });
  });
}

/// Exposes the notifier's pure math without a Riverpod container. The
/// notifier's build() reads a repository, but calculateLevel and
/// xpForLevel touch no state, so a subclass that skips build is enough
/// for the invariant checks above.
class _MathProbe extends UserDataNotifier {
  @override
  UserData build() => UserData.initial();
}
