import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/picks/hint_ledger.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_controller.dart';
import 'package:puzzle/data/purchase/plus_entitlement.dart';
import 'package:puzzle/data/purchase/plus_gateway.dart';
import 'package:puzzle/data/purchase/plus_store.dart';

/// The files in `test/fixtures/hive_1_1_1` were written by the store classes of
/// release 1.1.1 (commit 4bd89179) with the `hive` 2.2.3 that shipped in it.
/// 1.1.0 wrote the same rows with the same classes. They hold one purchase
/// that a launch check confirmed, two of three picks and one of three hints
/// used on 2026-12-01, and two opened games.
class _Store extends UnavailablePlusGateway {
  _Store(this.answer);

  final RestoreAnswer answer;

  @override
  Future<RestoreAnswer> restore() async => answer;
}

void main() {
  late Directory folder;
  late KeyValueStore plusRows;
  late KeyValueStore pickRows;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('released_data');
    for (final String box in <String>['plus', 'picks']) {
      File(
        'test/fixtures/hive_1_1_1/$box.hive',
      ).copySync('${folder.path}/$box.hive');
    }
    Hive.init(folder.path);
    plusRows = (await HiveKeyValueStore.open(PlusStore.boxName))!;
    pickRows = (await HiveKeyValueStore.open(PickLedger.boxName))!;
  });

  tearDown(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });

  for (final RestoreAnswer answer in RestoreAnswer.values) {
    if (answer == RestoreAnswer.revoked) continue;
    test(
      'a player who has Plus keeps it after the update (${answer.name})',
      () async {
        final PlusController plus = PlusController(
          store: PlusStore(plusRows),
          gateway: () => _Store(answer),
        );
        expect(plus.state.ownsPlus, isTrue, reason: 'before any store answer');
        expect(
          plus.state.entitlement.since,
          DateTime(2026, 11, 28, 20, 14, 5, 123, 456),
        );
        await plus.start();
        await plus.restore();
        expect(plus.state.ownsPlus, isTrue);

        // And from the disk, on the launch after that.
        await Hive.close();
        final KeyValueStore reopened = (await HiveKeyValueStore.open(
          PlusStore.boxName,
        ))!;
        final PlusEntitlement row = PlusStore(reopened).read();
        expect(row.ownsPlus, isTrue);
        expect(row.since, DateTime(2026, 11, 28, 20, 14, 5, 123, 456));
      },
    );
  }

  test('today\'s picks, hints and opened games carry over', () async {
    DateTime now = DateTime(2026, 12, 1, 18);
    final PickLedger picks = PickLedger(pickRows, now: () => now);
    final HintLedger hints = HintLedger(pickRows, now: () => now);
    expect(picks.today().used, 2);
    expect(hints.today().used, 1);
    expect(picks.hasOpened('sudoku'), isTrue);
    expect(picks.hasOpened('nonogram'), isTrue);
    expect(picks.hasOpened('akari'), isFalse);
    expect(pickRows.read('opened_damaged'), isNull);
    expect(pickRows.read('day_damaged'), isNull);

    now = DateTime(2026, 12, 2, 8);
    expect(picks.today().remaining, 3);
    expect(hints.today().remaining, 3);
  });

  test('a write to a real box reports whether it worked', () async {
    final PlusStore store = PlusStore(plusRows);
    final PlusEntitlement entitlement = PlusEntitlement.owned(
      since: DateTime(2026, 12, 3, 4, 5, 6, 7, 8),
    );
    expect(await store.write(entitlement), isTrue);
    expect(store.read(), entitlement);

    await Hive.close();
    expect(await store.write(entitlement), isFalse);
    expect(await store.clear(), isFalse);
  });
}
