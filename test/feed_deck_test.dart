import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/deal_preferences.dart';
import 'package:puzzle/data/game_categories.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/data/game_profiles.dart';
import 'package:puzzle/data/game_registry.dart';
import 'package:puzzle/ui/features/feed/deal_order.dart';
import 'package:puzzle/ui/features/feed/feed_deck.dart';

/// The feed's promise is that every card is new until the deck runs out, and
/// that the counter on the card is true. Both are properties of the order, not
/// of the screen, so they are tested here without a widget tree.
///
/// "The deck" means the Deal (`deckIds`, from `docs/CATALOG.md`), not the registry:
/// archived games are in the repo and never on a card.
void main() {
  final int total = deckIds.length;

  test('the pool is the whole deal when no category is given', () {
    final deck = FeedDeck(random: Random(7));
    expect(deck.deckSize, total);
    expect(total, lessThan(allGamesMetadata.length));
  });

  test('a category deck deals only from that category', () {
    final deck = FeedDeck(categoryId: 'LOGIC', random: Random(7));
    final expected = GameCategories.deck
        .where((g) => g.category == 'LOGIC')
        .length;
    expect(deck.deckSize, expected);

    final seen = <String>{};
    for (var i = 0; i < expected; i++) {
      final GameMetadata game = deck.gameAt(i);
      expect(game.category, 'LOGIC');
      seen.add(game.id);
    }
    expect(seen.length, expected, reason: 'a full pass is every puzzle once');
  });

  test('one pass deals every puzzle exactly once', () {
    final deck = FeedDeck(random: Random(11));
    final ids = [for (var i = 0; i < deck.deckSize; i++) deck.gameAt(i).id];

    expect(ids.length, total);
    expect(ids.toSet().length, total, reason: 'no card repeats inside a pass');
  });

  test('the deck never deals the same card twice in a row', () {
    // Small pools find a seam repeat fastest: check the first ten passes.
    final deck = FeedDeck(categoryId: 'SPATIAL', random: Random(3));
    final int size = deck.deckSize;
    String? previous;

    for (var i = 0; i < size * 10; i++) {
      final String id = deck.gameAt(i).id;
      expect(id, isNot(previous), reason: 'card $i repeated the one before it');
      previous = id;
    }
  });

  for (final bool retune in [false, true]) {
    test(
      'reshuffles keep recent games out of the next hand (retune: $retune)',
      () {
        final deck = FeedDeck(random: Random(11));
        final recent = <String>[];
        for (var i = 0; i < deck.deckSize * 3; i++) {
          final id = deck.gameAt(i).id;
          expect(recent, isNot(contains(id)), reason: 'repeat at card $i');
          recent.add(id);
          if (recent.length > minRepeatSpacing) recent.removeAt(0);
          if (retune && i % deck.deckSize == 0) {
            deck.gameAt(i + 2); // Face-down previews must not count as played.
            deck.updateHistory(
              DealHistory(liked: {recent.first}),
              keepThroughIndex: i,
              reweightFuture: true,
            );
          }
        }
      },
    );
  }

  test('small decks exhaust the other games before repeating', () {
    final keep = firstTenIds.take(5).toSet();
    final deck = FeedDeck(
      random: Random(17),
      hidden: deckIds.toSet().difference(keep),
    );
    expect(deck.deckSize, keep.length);
    for (var i = keep.length; i < keep.length * 3; i++) {
      expect(deck.gameAt(i).id, deck.gameAt(i - keep.length).id);
    }
  });

  test('the counter runs 1..deckSize and never exceeds it', () {
    final deck = FeedDeck(random: Random(5));
    final int size = deck.deckSize;

    expect(deck.positionInDeck(0), 1);
    expect(deck.positionInDeck(size - 1), size);
    // The next pass starts the counter over; it is a new deal, not page 314.
    expect(deck.positionInDeck(size), 1);
    expect(deck.positionInDeck(size * 2 + 4), 5);
  });

  test('hidden games are dropped before the first deal', () {
    final hidden = {GameCategories.deck[0].id, GameCategories.deck[1].id};
    final deck = FeedDeck(hidden: hidden, random: Random(2));

    expect(deck.deckSize, total - hidden.length);
    for (var i = 0; i < deck.deckSize; i++) {
      expect(hidden, isNot(contains(deck.gameAt(i).id)));
    }
  });

  test('hiding everything falls back to the whole deal', () {
    final all = deckIds.toSet();
    final deck = FeedDeck(hidden: all, random: Random(2));

    expect(deck.deckSize, total, reason: 'a preference cannot empty the app');
    expect(deck.gameAt(0).id, isNotEmpty);
  });

  test('the deck is lazily dealt: asking for card 0 does not build 313', () {
    final deck = FeedDeck(random: Random(9));
    deck.gameAt(0);
    // Asking twice is stable, and reaching card 3 deals only up to card 3.
    expect(deck.gameAt(0).id, deck.gameAt(0).id);
    expect(deck.gameAt(3).id, isNotEmpty);
  });

  test('reweightFuture keeps the prefix and re-orders rest of the pass', () {
    final deck = FeedDeck(random: Random(7));
    final int size = deck.deckSize;
    final List<String> initial = <String>[
      for (int i = 0; i < 12; i++) deck.gameAt(i).id,
    ];

    deck.updateHistory(
      const DealHistory(liked: <String>{'akari'}, disliked: <String>{'sudoku'}),
      keepThroughIndex: 4,
      reweightFuture: true,
    );

    for (int i = 0; i <= 4; i++) {
      expect(deck.gameAt(i).id, initial[i]);
    }

    final List<String> pass = <String>[
      for (int i = 0; i < size; i++) deck.gameAt(i).id,
    ];
    expect(pass.sublist(0, 5), initial.sublist(0, 5));
    expect(pass.toSet().length, size, reason: 'no duplicates in the pass');
    expect(pass.toSet(), deckIds.toSet());
    for (int i = 1; i < pass.length; i++) {
      expect(
        dealFamilyOf(pass[i]),
        isNot(dealFamilyOf(pass[i - 1])),
        reason: 'reordered cards $i and ${i - 1} share a family',
      );
    }
  });

  test('blocking a card mid-pass keeps pass 2 complete and duplicate-free', () {
    final deck = FeedDeck(random: Random(7));
    expect(deck.deckSize, total);
    final String blockedId = deck.gameAt(4).id;
    deck.updateHistory(
      DealHistory(blocked: <String>{blockedId}),
      keepThroughIndex: 4,
    );
    expect(deck.deckSize, total - 1);

    final List<String> pass2 = <String>[
      for (int i = total - 1; i < (total - 1) * 2; i++) deck.gameAt(i).id,
    ];
    expect(pass2.length, total - 1);
    expect(pass2.toSet().length, total - 1, reason: 'no duplicates in pass 2');
    expect(pass2.toSet(), deckIds.toSet().difference(<String>{blockedId}));
  });

  test('undoing a block mid-pass keeps pass 2 duplicate-free', () {
    final deck = FeedDeck(
      random: Random(7),
      history: const DealHistory(blocked: <String>{'akari'}),
    );
    final int blockedSize = deck.deckSize;
    expect(blockedSize, total - 1);
    deck.gameAt(3);
    deck.updateHistory(const DealHistory(), keepThroughIndex: 3);
    expect(deck.deckSize, total);

    final List<String> pass2 = <String>[
      for (int i = total; i < total * 2; i++) deck.gameAt(i).id,
    ];
    expect(pass2.length, total);
    expect(pass2.toSet().length, total, reason: 'no duplicates in pass 2');
    expect(pass2.toSet(), deckIds.toSet());
  });

  test(
    'switching locale mid-pass keeps pass 2 duplicate-free and Word-free',
    () {
      final deck = FeedDeck(random: Random(7));
      expect(deck.deckSize, total);
      deck.gameAt(3);
      deck.updateHistory(
        const DealHistory(localeCode: 'pt'),
        keepThroughIndex: 3,
      );
      final int ptSize = deck.deckSize;
      expect(ptSize, lessThan(total));
      expect(ptSize, 81);

      final List<String> pass2 = <String>[
        for (int i = ptSize; i < ptSize * 2; i++) deck.gameAt(i).id,
      ];
      expect(pass2.length, ptSize);
      expect(pass2.toSet().length, ptSize, reason: 'no duplicates in pass 2');
      for (final String id in pass2) {
        expect(
          cardKindOf(id),
          isNot(CardKind.word),
          reason: '$id is a Word card in a Portuguese pass',
        );
      }
    },
  );

  test('multi-pass rhythm is continuous across the pass seam', () {
    final deck = FeedDeck(random: Random(7));
    final int size = deck.deckSize;
    final List<String> ids = <String>[
      for (int i = 0; i < size * 2; i++) deck.gameAt(i).id,
    ];

    for (int i = 0; i < ids.length; i++) {
      final CardKind expected = dealRhythm[i % dealRhythm.length];
      final CardKind actual = cardKindOf(ids[i]);
      expect(
        actual == expected || actual == CardKind.think,
        isTrue,
        reason: 'card $i (${ids[i]}) expected $expected, got $actual',
      );
      if (i > 0) {
        expect(
          dealFamilyOf(ids[i]),
          isNot(dealFamilyOf(ids[i - 1])),
          reason: 'cards ${i - 1} and $i share a family',
        );
        final CardKind prev = cardKindOf(ids[i - 1]);
        if (prev == CardKind.word) {
          expect(cardKindOf(ids[i]), isNot(CardKind.word));
        }
        if (prev == CardKind.snap) {
          expect(cardKindOf(ids[i]), isNot(CardKind.snap));
        }
      }
    }
    expect(
      cardKindOf(ids[size]),
      isNot(cardKindOf(ids[size - 1])),
      reason: 'pass seam repeats the previous kind',
    );
  });

  test('a returning player who skips does not restart the opening hand', () {
    List<String> hand(bool includeFirstTen) {
      final deck = FeedDeck(
        random: Random(42),
        includeFirstTen: includeFirstTen,
        history: const DealHistory(cardsSeen: 70),
      );
      final first = deck.gameAt(0).id;
      deck.gameAt(3);
      deck.updateHistory(
        DealHistory(cardsSeen: 71, quickSkips: {first: 1}),
        keepThroughIndex: 1,
      );
      return [for (var i = 0; i < 10; i++) deck.gameAt(i).id];
    }

    expect(hand(true), hand(false));
  });

  test('mid-pass preference update preserves remaining tuned first ten', () {
    final deck = FeedDeck(random: Random(42), includeFirstTen: true);
    final String first = deck.gameAt(0).id;
    expect(first, firstTenIds.first);

    const DealHistory mathHistory = DealHistory(
      cardsSeen: 0,
      localeCode: 'en',
      preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
    );
    deck.updateHistory(mathHistory, keepThroughIndex: 0);
    expect(deck.gameAt(0).id, first);

    final List<String> expectedRest = <String>[
      for (final String id in firstTenFor(mathHistory))
        if (id != first) id,
    ];
    final List<String> actualRest = <String>[
      for (int i = 1; i <= 9; i++) deck.gameAt(i).id,
    ];
    expect(actualRest, expectedRest);
    expect(<String>{first, ...actualRest}.length, 10);
  });

  test('a preference change mid-pass reorders tail without the flag', () {
    final deck = FeedDeck(random: Random(3));
    final int size = deck.deckSize;
    final List<String> initial = <String>[
      for (int i = 0; i < 8; i++) deck.gameAt(i).id,
    ];

    deck.updateHistory(
      const DealHistory(preferredTastes: <PuzzleTaste>{PuzzleTaste.math}),
      keepThroughIndex: 2,
    );

    expect(<String>[
      for (int i = 0; i <= 2; i++) deck.gameAt(i).id,
    ], initial.sublist(0, 3));
    final List<String> pass = <String>[
      for (int i = 0; i < size; i++) deck.gameAt(i).id,
    ];
    expect(pass.toSet().length, size);
    expect(pass.toSet(), deckIds.toSet());
  });

  test('onboarding completion with keepThroughIndex -1 restarts pass 1', () {
    final deck = FeedDeck(random: Random(42), includeFirstTen: true);
    final List<String> initial = <String>[
      for (int i = 0; i < 10; i++) deck.gameAt(i).id,
    ];
    expect(initial, firstTenIds);

    const DealHistory mathHistory = DealHistory(
      cardsSeen: 0,
      localeCode: 'en',
      preferredTastes: <PuzzleTaste>{PuzzleTaste.math},
    );
    deck.updateHistory(mathHistory);

    final List<String> restarted = <String>[
      for (int i = 0; i < 10; i++) deck.gameAt(i).id,
    ];
    expect(restarted.first, 'game_2048');
    expect(restarted, firstTenFor(mathHistory));
    expect(restarted.toSet(), firstTenIds.toSet());

    // Completing onboarding again with quick taste restarts again.
    const DealHistory quickHistory = DealHistory(
      cardsSeen: 0,
      localeCode: 'en',
      preferredTastes: <PuzzleTaste>{PuzzleTaste.quick},
    );
    deck.updateHistory(quickHistory);
    final List<String> quickRestart = <String>[
      for (int i = 0; i < 10; i++) deck.gameAt(i).id,
    ];
    expect(quickRestart.first, 'color_match');
    expect(quickRestart, firstTenFor(quickHistory));
  });
}
