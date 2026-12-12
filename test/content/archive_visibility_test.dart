import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_categories.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/data/game_registry.dart';

void main() {
  test('the retired switch is absent from localized settings', () {
    for (final file in Directory('lib/l10n').listSync().whereType<File>()) {
      if (!file.path.endsWith('.arb') && !file.path.endsWith('.dart')) continue;
      expect(file.readAsStringSync(), isNot(contains('showArchivedGames')),
          reason: file.path);
    }
  });

  test('release registry contains every visible game and no archived game', () {
    final ids = allGamesMetadata.map((game) => game.id).toSet();
    expect(ids, visibleIds);
    expect(ids.intersection(archivedIds), isEmpty);
  });

  test('release registry does not import archived game source', () {
    final source = File('lib/data/game_registry.dart').readAsStringSync();
    for (final id in archivedIds) {
      expect(source, isNot(contains('/games/$id/')), reason: id);
    }
  });

  test('archived ids cannot be found, searched, or dealt', () {
    for (final id in archivedIds) {
      expect(GameFeed.find(id), isNull, reason: id);
      expect(
        GameFeed.browse(
          searchQuery: id,
          selectedCategory: 'ALL',
          localizedTitles: const {},
        ).any((game) => game.id == id),
        isFalse,
        reason: id,
      );
    }
    expect(GameCategories.library().map((game) => game.id).toSet(), visibleIds);
    expect(
      GameFeed.feedPool().every((game) => visibleIds.contains(game.id)),
      isTrue,
    );
  });

  test('a player hidden game stays out of browse and deal', () {
    final id = GameCategories.deck.first.id;
    expect(
      GameFeed.browse(
        searchQuery: '',
        selectedCategory: 'ALL',
        localizedTitles: const {},
        hiddenIds: {id},
      ).any((game) => game.id == id),
      isFalse,
    );
    expect(
      GameFeed.feedPool(exclude: {id}).any((game) => game.id == id),
      isFalse,
    );
  });
}
