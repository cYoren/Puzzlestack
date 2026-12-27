// The alias registry must stay complete: every visible game appears in it,
// every app_id it names is real, no alias maps to two canonical puzzles,
// and the Tatham list stays at the full 40.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';

String norm(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

void main() {
  test('puzzle aliases cover every visible game without collisions', () {
    final data = jsonDecode(
      File('tool/puzzle_aliases.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final entries = (data['entries'] as List).cast<Map<String, dynamic>>();
    final seen = <String, String>{};
    final covered = <String>{};
    var tatham = 0;
    for (final e in entries) {
      final canonical = e['canonical'] as String;
      if ((e['source'] as String).startsWith('tatham')) tatham++;
      final appId = e['app_id'] as String?;
      if (appId != null) {
        expect(gameProfiles.containsKey(appId), isTrue,
            reason: '$canonical points at missing game $appId');
        covered.add(appId);
      } else {
        expect(e['status'], 'absent', reason: canonical);
      }
      for (final name in [
        canonical,
        ...(e['aliases'] as List).cast<String>()
      ]) {
        final n = norm(name);
        if (seen.containsKey(n)) {
          expect(seen[n], canonical, reason: 'alias "$name" collides');
        }
        seen[n] = canonical;
      }
    }
    expect(tatham, 40, reason: 'Tatham collection list must stay complete');
    final visible = gameProfiles.entries
        .where((e) => e.value.tier != GameTier.archive)
        .map((e) => e.key)
        .toSet();
    expect(visible.difference(covered), isEmpty,
        reason: 'visible games missing from tool/puzzle_aliases.json');
  });
}
