import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/app_stores.dart';
import 'package:puzzle/data/game_tiers.dart';
import 'package:puzzle/data/key_value_store.dart';
import 'package:puzzle/data/picks/pick_ledger.dart';
import 'package:puzzle/data/purchase/plus_store.dart';
import 'package:puzzle/data/repositories/user_repository.dart';

void main() {
  test('opens the independent startup stores concurrently', () async {
    final Completer<void> users = Completer<void>();
    final Completer<void> stats = Completer<void>();
    final Completer<KeyValueStore?> plus = Completer<KeyValueStore?>();
    final Completer<KeyValueStore?> picks = Completer<KeyValueStore?>();
    final Completer<KeyValueStore?> tiers = Completer<KeyValueStore?>();
    final List<String> opened = <String>[];
    var userCalls = 0;
    var statsCalls = 0;
    var finished = false;

    final Future<AppStores> pending = openAppStores(
      initUserRepository: () {
        userCalls++;
        return users.future;
      },
      initGameStats: () {
        statsCalls++;
        return stats.future;
      },
      openStore: (String name) {
        opened.add(name);
        if (name == PlusStore.boxName) return plus.future;
        if (name == PickLedger.boxName) return picks.future;
        if (name == GameTierStore.boxName) return tiers.future;
        return Future<KeyValueStore?>.value(null);
      },
    );
    pending.whenComplete(() => finished = true);

    await Future<void>.delayed(Duration.zero);
    expect(userCalls, 1);
    expect(statsCalls, 1);
    // All four independent boxes start before the first one completes.
    expect(
      opened,
      unorderedEquals(<String>[PlusStore.boxName, PickLedger.boxName]),
    );
    // The tier store shares the stats box, so it waits for stats to finish.
    expect(opened, isNot(contains(GameTierStore.boxName)));

    plus.complete(MemoryKeyValueStore(<String, Object?>{'plus': 'yes'}));
    picks.complete(null);
    stats.complete();
    for (var i = 0; i < 10 && !opened.contains(GameTierStore.boxName); i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(finished, isFalse);
    expect(opened, contains(GameTierStore.boxName));

    tiers.complete(
      MemoryKeyValueStore(<String, Object?>{'tier.sudoku': 'hard'}),
    );
    users.complete();

    final AppStores stores = await pending;
    expect(stores.userRepository, isA<UserRepository>());
    expect(stores.plusStore.read('plus'), 'yes');
    expect(stores.pickStore, isA<SessionKeyValueStore>());
    expect(stores.gameTierStore.tierFor('sudoku'), 'hard');
  });
}
