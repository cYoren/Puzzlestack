import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'archived_ids.dart';

class BoundaryViolation {
  const BoundaryViolation(this.source, this.target, this.reason);

  final String source;
  final String target;
  final String reason;

  @override
  String toString() => '$source -> $target: $reason';
}

/// The assist dispatcher adapts these existing game providers. New adapters
/// require moving the dispatch mechanism below the feature layer instead.
const _assistAdapters = <String>[
  'abcd',
  'akari',
  'ascent',
  'boats',
  'bricks',
  'clusters',
  'crossing',
  'cube',
  'dominosa',
  'futoshiki',
  'galaxies',
  'inertia',
  'kurodoko',
  'lights_out',
  'magnets',
  'map',
  'mathrax',
  'netslide',
  'nurikabe',
  'pegs',
  'rome',
  'salad',
  'same_game',
  'seismic',
  'signpost',
  'skyscrapers',
  'slitherlink',
  'sudoku',
  'tents_and_trees',
  'twiddle',
  'water_sort',
];

/// Exact existing edges. Each entry must remain in use; new edges fail.
final existingBoundaryExceptions = <String>{
  for (final game in _assistAdapters)
    'ui/core/assist/game_assist.dart -> ui/features/games/$game/${game}_provider.dart',
  'data/daily/daily_five.dart -> ui/features/feed/deal_order.dart',
  'ui/core/assist/game_launch.dart -> ui/features/feed/feed_session.dart',
  'ui/core/assist/game_launch.dart -> ui/features/home/stack_chooser_sheet.dart',
  'ui/core/assist/game_launch.dart -> ui/features/plus/plus_sheet.dart',
  'ui/core/assist/hint_request.dart -> ui/features/plus/plus_sheet.dart',
  'ui/core/juice/game_scaffold.dart -> ui/features/feed/feed_session.dart',
  'widgets/game_completion_dialog.dart -> ui/features/feed/feed_session.dart',
  'widgets/game_completion_dialog.dart -> ui/features/plus/plus_sheet.dart',
};

List<BoundaryViolation> findImportBoundaryViolations(
  Directory libDirectory, {
  Set<String>? exceptions,
}) {
  exceptions ??= existingBoundaryExceptions;
  final files = _sourceFiles(libDirectory);
  final violations = <BoundaryViolation>[];
  final usedExceptions = <String>{};

  for (final source in files) {
    final sourceRelative = _relative(libDirectory, source);
    final sourceArea = _area(sourceRelative);
    final sourceGame = _game(sourceRelative);
    for (final uri in _directives(source)) {
      final target = _resolve(libDirectory, source, uri, files);
      if (target == null) continue;
      final targetRelative = _relative(libDirectory, target);
      final targetArea = _area(targetRelative);
      final targetGame = _game(targetRelative);

      String? reason;
      if (sourceArea == 'core' && targetArea != 'core') {
        reason = 'core must stay independent of app layers';
      } else if (sourceArea == 'data' &&
          !_isRegistryMetadataEdge(sourceRelative, targetRelative) &&
          {'ui-core', 'ui-feature', 'widgets'}.contains(targetArea)) {
        reason = 'data must not depend on UI';
      } else if (sourceArea == 'utils' &&
          {
            'data',
            'providers',
            'ui-core',
            'ui-feature',
            'widgets',
          }.contains(targetArea)) {
        reason = 'utils must not depend on app or UI state';
      } else if (sourceArea == 'widgets' &&
          {'ui-core', 'ui-feature'}.contains(targetArea)) {
        reason = 'widgets must not depend on feature screens';
      } else if (sourceArea == 'ui-core' && targetArea == 'ui-feature') {
        reason = 'shared UI must not depend on feature screens';
      } else if (sourceRelative.startsWith('ui/features/games/shared/') &&
          targetGame != null) {
        reason = 'shared game code must not depend on a game';
      } else if (sourceGame != null &&
          targetGame != null &&
          sourceGame != targetGame) {
        reason = 'game modules must not depend on another game';
      }

      if (reason != null) {
        final edge = '$sourceRelative -> $targetRelative';
        if (exceptions.contains(edge)) {
          usedExceptions.add(edge);
        } else {
          violations.add(
            BoundaryViolation(sourceRelative, targetRelative, reason),
          );
        }
      }
    }
  }
  for (final stale in exceptions.difference(usedExceptions)) {
    violations.add(
      BoundaryViolation(stale, '', 'stale exception must be removed'),
    );
  }
  return violations;
}

List<String> findDeadFiles(
  Directory libDirectory, {
  List<String> entryPoints = const ['main.dart'],
}) {
  final files = _sourceFiles(libDirectory);
  final reachable = _reachableFiles(libDirectory, files, entryPoints);

  return files
      .difference(reachable)
      .map((file) => _relative(libDirectory, file))
      .where((file) {
        // Archived games leave the release graph but keep their source in lib.
        final game = _game(file);
        return game == null || !archivedGameIds.contains(game);
      })
      .toList()
    ..sort();
}

/// Archived source must remain in the repo without entering the release graph.
List<String> findReachableArchivedFiles(
  Directory libDirectory, {
  List<String> entryPoints = const ['main.dart'],
}) {
  final files = _sourceFiles(libDirectory);
  return _reachableFiles(
      libDirectory,
      files,
      entryPoints,
    ).map((file) => _relative(libDirectory, file)).where((file) {
      final game = _game(file);
      return game != null && archivedGameIds.contains(game);
    }).toList()
    ..sort();
}

Set<String> _reachableFiles(
  Directory libDirectory,
  Set<String> files,
  List<String> entryPoints,
) {
  final reachable = <String>{};
  final pending = <String>[];
  for (final entryPoint in entryPoints) {
    final entry = libDirectory.absolute.uri.resolve(entryPoint).toFilePath();
    if (!files.contains(entry)) {
      throw StateError('Missing dead-code entry point: $entryPoint');
    }
    pending.add(entry);
  }

  while (pending.isNotEmpty) {
    final source = pending.removeLast();
    if (!reachable.add(source)) continue;
    for (final uri in _directives(source)) {
      final target = _resolve(libDirectory, source, uri, files);
      if (target != null && !reachable.contains(target)) pending.add(target);
    }
  }

  return reachable;
}

Set<String> _sourceFiles(Directory libDirectory) => libDirectory.absolute
    .listSync(recursive: true)
    .whereType<File>()
    .map((file) => file.absolute.path)
    .where((path) => path.endsWith('.dart') && !_isGenerated(path))
    .toSet();

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') || path.endsWith('.freezed.dart');

Iterable<String> _directives(String source) sync* {
  final unit = parseString(content: File(source).readAsStringSync()).unit;
  for (final directive in unit.directives) {
    if (directive is UriBasedDirective) {
      final uri = directive.uri.stringValue;
      if (uri != null) yield uri;
    }
    if (directive is ImportDirective) {
      for (final configuration in directive.configurations) {
        final uri = configuration.uri.stringValue;
        if (uri != null) yield uri;
      }
    } else if (directive is ExportDirective) {
      for (final configuration in directive.configurations) {
        final uri = configuration.uri.stringValue;
        if (uri != null) yield uri;
      }
    }
  }
}

String? _resolve(
  Directory libDirectory,
  String source,
  String uri,
  Set<String> files,
) {
  if (uri.startsWith('dart:') ||
      uri.startsWith('package:') && !uri.startsWith('package:puzzle/')) {
    return null;
  }
  final target = uri.startsWith('package:puzzle/')
      ? libDirectory.absolute.uri.resolve(
          uri.substring('package:puzzle/'.length),
        )
      : File(source).uri.resolve(uri);
  final path = target.normalizePath().toFilePath();
  return files.contains(path) ? path : null;
}

String _relative(Directory root, String file) => file
    .substring(root.absolute.path.length + 1)
    .replaceAll(Platform.pathSeparator, '/');

String _area(String relative) {
  if (relative.startsWith('core/')) return 'core';
  if (relative.startsWith('data/')) return 'data';
  if (relative.startsWith('providers/')) return 'providers';
  if (relative.startsWith('utils/')) return 'utils';
  if (relative.startsWith('widgets/')) return 'widgets';
  if (relative.startsWith('ui/core/')) return 'ui-core';
  if (relative.startsWith('ui/features/')) return 'ui-feature';
  return 'root';
}

String? _game(String relative) {
  final match = RegExp(r'^ui/features/games/([^/]+)/').firstMatch(relative);
  final game = match?.group(1);
  return game == 'shared' ? null : game;
}

bool _isRegistryMetadataEdge(String source, String target) =>
    source == 'data/game_registry.dart' &&
    RegExp(r'^ui/features/games/([^/]+)/\1_metadata\.dart$').hasMatch(target);
