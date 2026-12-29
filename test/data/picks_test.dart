import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/picks/pick_gate.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';

/// A disk that answers late, so two taps overlap while the first is saved.
class _SlowRows extends MemoryKeyValueStore {
  _SlowRows([super.seed]);

  @override
  Future<bool> write(String key, Object? value) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return super.write(key, value);
  }
}

class _FullDisk extends MemoryKeyValueStore {
  @override
  Future<bool> write(String key, Object? value) async => false;
}

/// The pick rule, played out day by day.
///
/// Everything here is the app's own data layer with a clock and a store poser,
/// because the rule is one function and a screen that repeated it would be the
/// fifth place it could disagree with itself.
/// A disk that never answers a write.
class _StuckDisk extends MemoryKeyValueStore {
  _StuckDisk([super.seed]);

  @override
  Future<bool> write(String key, Object? value) => Completer<bool>().future;
}

/// Saves every row except the copy of a damaged one.
class _NoCopyStore extends MemoryKeyValueStore {
  _NoCopyStore(super.seed);

  @override
  Future<bool> write(String key, Object? value) async =>
      !key.endsWith('_damaged') && await super.write(key, value);
}

void main() {
  late MemoryKeyValueStore rows;
  late DateTime now;
  bool plus = false;

  PickGate gate() => PickGate(
        ledger: PickLedger(rows, now: () => now),
        hasPlus: () => plus,
      );

  setUp(() {
    rows = MemoryKeyValueStore();
    now = DateTime(2026, 11, 16, 10, 30);
    plus = false;
  });

  group('the free allowance', () {
    test('the first play of a game is free, and does not spend a pick',
        () async {
      final PickGate picks = gate();

      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.firstPlay));
      expect(await picks.request('nonogram'),
          const PickAllowed(PickReason.firstPlay));
      expect(await picks.request('akari'),
          const PickAllowed(PickReason.firstPlay));

      // Three first plays were free; today's counter is still untouched.
      expect(PickLedger(rows, now: () => now).today().used, 0);
      expect(await picks.request('hitori'),
          const PickAllowed(PickReason.firstPlay));
    });

    test('re-opening a game you have already played costs one of three',
        () async {
      final PickGate picks = gate();
      await picks.request('sudoku'); // first play, free

      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(await picks.request('sudoku'),
          const PickRefused(usedToday: 3, freePerDay: 3));
    });

    test('a refusal spends nothing and says exactly how many were used',
        () async {
      final PickGate picks = gate();
      await picks.request('sudoku');
      for (var i = 0; i < 3; i++) {
        await picks.request('sudoku');
      }

      expect(await picks.request('sudoku'),
          const PickRefused(usedToday: 3, freePerDay: 3));
      expect(await picks.request('sudoku'),
          const PickRefused(usedToday: 3, freePerDay: 3),
          reason: 'asking twice must not cost two picks');
      expect(PickLedger(rows, now: () => now).today().used, 3);
    });

    test('the first play of a new game is still free when picks are gone',
        () async {
      final PickGate picks = gate();
      await picks.request('sudoku');
      for (var i = 0; i < 3; i++) {
        await picks.request('sudoku');
      }

      expect(await picks.request('nonogram'),
          const PickAllowed(PickReason.firstPlay),
          reason:
              'the free first play is the promise that the app stays usable');
    });
  });

  group('a zero means one thing', () {
    test('no picks used is not "out of picks"', () async {
      const PickDay today = PickDay(day: '2026-11-16');
      expect(today.used, 0);
      expect(today.remaining, 3);
      expect(today.exhausted, isFalse);
    });

    test('a row from another day reads as today with nothing used', () async {
      rows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': '2026-11-15', 'used': 3},
      });
      final PickDay today = await PickLedger(rows, now: () => now).today();
      expect(today.used, 0);
      expect(today.day, '2026-11-16');
    });

    test('a missing row is today with nothing used', () {
      expect(
          PickLedger(MemoryKeyValueStore(), now: () => now).today()
              .used,
          0);
    });
  });

  group('Plus', () {
    test('lifts the count entirely', () async {
      plus = true;
      final PickGate picks = gate();
      await picks.request('sudoku');

      for (var i = 0; i < 20; i++) {
        expect(
            await picks.request('sudoku'), const PickAllowed(PickReason.plus));
      }
    });

    test('is read at the moment of the pick, not cached', () async {
      final PickGate picks = gate();
      await picks.request('sudoku');
      for (var i = 0; i < 3; i++) {
        await picks.request('sudoku');
      }
      expect(await picks.request('sudoku'), isA<PickRefused>());

      plus = true;
      expect(await picks.request('sudoku'), const PickAllowed(PickReason.plus));
    });

    test('does not spend the free allowance while it is on', () async {
      plus = true;
      final PickGate picks = gate();
      await picks.request('sudoku');
      await picks.request('sudoku');
      expect(PickLedger(rows, now: () => now).today().used, 0);
    });
  });

  group('a new day', () {
    test('gives the three picks back', () async {
      final PickGate picks = gate();
      await picks.request('sudoku');
      for (var i = 0; i < 3; i++) {
        await picks.request('sudoku');
      }
      expect(await picks.request('sudoku'), isA<PickRefused>());

      now = DateTime(2026, 11, 17, 0, 1);
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(PickLedger(rows, now: () => now).today().used, 1);
    });

    test('never carries yesterday\'s count across midnight', () async {
      final PickLedger ledger = PickLedger(rows, now: () => now);
      await ledger.spend();
      await ledger.spend();
      await ledger.spend();
      expect(ledger.today().used, 3);

      now = DateTime(2026, 11, 17, 0, 0, 1);
      expect(ledger.today().used, 0);
      // And the first pick of the new day is the first, not the fourth.
      await ledger.spend();
      expect(rows.read(PickLedger.dayKey), {'day': '2026-11-17', 'used': 1});
    });

    test('keeps remembering which games were played', () async {
      final PickGate picks = gate();
      await picks.request('sudoku');
      for (var i = 0; i < 3; i++) {
        await picks.request('sudoku');
      }

      now = DateTime(2026, 11, 17, 9);
      // Still a game that has been opened before, so it costs a pick rather
      // than being free again.
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
    });
  });

  group('asking is not spending', () {
    test('a preview the player walks away from costs nothing', () async {
      final PickGate picks = gate();

      // The size chooser opens before the board; the player closes it. Twice.
      expect(await picks.preview('sudoku'),
          const PickAllowed(PickReason.firstPlay));
      expect(await picks.preview('sudoku'),
          const PickAllowed(PickReason.firstPlay));

      final PickLedger ledger = PickLedger(rows, now: () => now);
      expect(ledger.hasOpened('sudoku'), isFalse,
          reason: 'a game whose board never opened was never played');
      expect(ledger.today().used, 0);

      // And the free first play is still there when the player does open it.
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.firstPlay));
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
    });

    test('a pick is charged once, when the board opens', () async {
      final PickGate picks = gate();
      await picks.request('sudoku'); // first play, remembered

      final PickDecision decision = await picks.preview('sudoku');
      expect(decision, const PickAllowed(PickReason.freeAllowance));
      expect(PickLedger(rows, now: () => now).today().used, 0,
          reason: 'nothing is spent until the board opens');

      expect(await picks.request('sudoku'), decision);
      expect(PickLedger(rows, now: () => now).today().used, 1);
    });

    test('a refusal, and Plus, write nothing', () async {
      final PickGate picks = gate();
      await picks.request('sudoku'); // first play, remembered
      for (int i = 0; i < freePicksPerDay; i++) {
        await picks.request('sudoku');
      }
      expect(PickLedger(rows, now: () => now).today().used, 3);

      final PickDecision refused = await picks.request('sudoku');
      expect(refused, isA<PickRefused>());
      expect(PickLedger(rows, now: () => now).today().used, 3,
          reason: 'a refusal spends nothing');

      plus = true;
      await picks.request('sudoku');
      expect(PickLedger(rows, now: () => now).today().used, 3,
          reason: 'a Plus opening costs no pick');
      expect(await picks.preview('sudoku'),
          const PickAllowed(PickReason.plus));
    });
  });

  group('the decision and the charge are one step', () {
    test('two openings at two of three used: one opens, one is refused',
        () async {
      rows = _SlowRows({
        PickLedger.dayKey: {'day': '2026-11-16', 'used': 2},
        PickLedger.openedKey: ['sudoku', 'akari'],
      });
      final PickGate picks = gate();
      // Both surfaces were told "allowed" while one pick was left.
      expect(await picks.preview('sudoku'), isA<PickAllowed>());
      expect(await picks.preview('akari'), isA<PickAllowed>());

      final List<PickDecision> both = await Future.wait(<Future<PickDecision>>[
        picks.request('sudoku'),
        picks.request('akari'),
      ]);
      expect(both, const <PickDecision>[
        PickAllowed(PickReason.freeAllowance),
        PickRefused(usedToday: 3, freePerDay: 3),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(rows.read(PickLedger.dayKey), {'day': '2026-11-16', 'used': 3});
    });

    test('a first play is free once, also when two openings overlap', () async {
      rows = _SlowRows();
      final PickGate picks = gate();
      final List<PickDecision> both = await Future.wait(<Future<PickDecision>>[
        picks.request('sudoku'),
        picks.request('sudoku'),
      ]);
      expect(both, const <PickDecision>[
        PickAllowed(PickReason.firstPlay),
        PickAllowed(PickReason.freeAllowance),
      ]);
    });

    test('a look from before midnight charges the new day', () async {
      rows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': '2026-11-16', 'used': 2},
        PickLedger.openedKey: ['sudoku'],
      });
      final PickGate picks = gate();
      await picks.preview('sudoku');
      now = DateTime(2026, 11, 17, 0, 0, 1);
      await picks.request('sudoku');
      expect(rows.read(PickLedger.dayKey), {'day': '2026-11-17', 'used': 1});
    });

    test('a look with Plus opens nothing once Plus is gone', () async {
      rows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': '2026-11-16', 'used': 3},
        PickLedger.openedKey: ['sudoku'],
      });
      plus = true;
      final PickGate picks = gate();
      expect(await picks.preview('sudoku'), const PickAllowed(PickReason.plus));
      plus = false;
      expect(await picks.request('sudoku'), isA<PickRefused>());
      plus = true;
      expect(await picks.request('sudoku'), const PickAllowed(PickReason.plus));
    });

    test('a look at one game does not pay for another', () async {
      rows = MemoryKeyValueStore({
        PickLedger.openedKey: ['sudoku'],
      });
      final PickGate picks = gate();
      expect(await picks.preview('akari'),
          const PickAllowed(PickReason.firstPlay));
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
    });
  });

  test('a pick is answered before the disk is, so none is paid and not played',
      () async {
    rows = _StuckDisk({
      PickLedger.openedKey: <String>['sudoku'],
    });
    final PickGate picks = gate();
    expect(
      await picks.request('sudoku').timeout(const Duration(seconds: 1)),
      const PickAllowed(PickReason.freeAllowance),
    );
    expect(
      await picks.request('akari').timeout(const Duration(seconds: 1)),
      const PickAllowed(PickReason.firstPlay),
    );
  });

  test('a small overrun by a released version is a spent day, not damage', () {
    rows = MemoryKeyValueStore({
      PickLedger.dayKey: {'day': '2026-11-16', 'used': 5},
    });
    expect(PickLedger(rows, now: () => now).remainingToday(), 0);
  });

  group('a disk that saves nothing', () {
    test('still counts picks and first plays for the session', () async {
      rows = _FullDisk();
      final PickGate picks = gate();
      expect(await picks.request('sudoku'),
          const PickAllowed(PickReason.firstPlay));
      for (int i = 0; i < 3; i++) {
        expect(await picks.request('sudoku'),
            const PickAllowed(PickReason.freeAllowance));
      }
      expect(await picks.request('sudoku'), isA<PickRefused>());
      now = DateTime(2026, 11, 17, 9);
      expect(await picks.request('sudoku'), isA<PickAllowed>());
    });
  });

  group('a damaged ledger', () {
    test('leaves one pick today and three tomorrow', () async {
      for (final Object damaged in <Object>[
        'nonsense',
        <Object?>[],
        {'day': '2026-11-16', 'used': -5},
        {'day': '2026-11-16', 'used': 7},
        {'day': '2026-11-16', 'used': 50},
        {'day': '2026-11-16'},
        {'used': 1},
        {'day': 'soon', 'used': 1},
      ]) {
        now = DateTime(2026, 11, 16, 10, 30);
        rows = MemoryKeyValueStore({PickLedger.dayKey: damaged});
        final PickLedger ledger = PickLedger(rows, now: () => now);
        expect(ledger.remainingToday(), 1, reason: '$damaged');
        await pumpEventQueue();
        expect(rows.read('day_damaged'), damaged, reason: 'kept, not lost');
        expect(ledger.remainingToday(), 1);

        now = DateTime(2026, 11, 17, 9);
        expect(PickLedger(rows, now: () => now).remainingToday(), 3);
      }
    });

    test('a damaged row stays until its copy is on disk', () async {
      final _NoCopyStore disk = _NoCopyStore({PickLedger.dayKey: 'nonsense'});
      final PickLedger ledger = PickLedger(disk, now: () => now);
      expect(ledger.remainingToday(), 1);
      await ledger.spend();
      expect(disk.read(PickLedger.dayKey), 'nonsense');
      expect(ledger.remainingToday(), 0, reason: 'counted for the session');
    });

    test('a damaged row of a finished day is just a finished day', () {
      rows = MemoryKeyValueStore({
        PickLedger.dayKey: {'day': '2026-11-15', 'used': 'x'},
      });
      expect(PickLedger(rows, now: () => now).remainingToday(), 3);
    });

    test('does not make played games free again, nor charge for new ones',
        () async {
      for (final Object damaged in <Object>[
        'nonsense',
        <Object?>['akari', 7, null],
      ]) {
        rows = MemoryKeyValueStore({PickLedger.openedKey: damaged});
        final PickGate picks = PickGate(
          ledger: PickLedger(
            rows,
            now: () => now,
            playedBefore: () => <String>['sudoku'],
          ),
          hasPlus: () => false,
        );
        expect(await picks.request('sudoku'),
            const PickAllowed(PickReason.freeAllowance));
        expect(await picks.request('hitori'),
            const PickAllowed(PickReason.firstPlay));
        await pumpEventQueue();
        expect(rows.read('opened_damaged'), damaged);
        expect(rows.read(PickLedger.openedKey),
            containsAll(<String>['sudoku', 'hitori']));
        if (damaged is List) {
          expect(rows.read(PickLedger.openedKey), contains('akari'));
        }
      }
    });
  });

  group('persistence', () {
    test('a relaunch remembers today\'s picks and the games opened', () async {
      final PickGate before = gate();
      await before.request('sudoku');
      await before.request('sudoku');

      final PickGate after = gate();
      expect(await after.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(await after.request('sudoku'),
          const PickAllowed(PickReason.freeAllowance));
      expect(await after.request('sudoku'),
          const PickRefused(usedToday: 3, freePerDay: 3));
    });
  });
}
