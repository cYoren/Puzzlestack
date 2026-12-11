import 'dart:io';

import 'static_guardrails.dart';

void main() {
  final deadFiles = findDeadFiles(Directory('lib'));
  final reachableArchivedFiles = findReachableArchivedFiles(Directory('lib'));
  if (deadFiles.isEmpty && reachableArchivedFiles.isEmpty) {
    stdout.writeln('Dead source files: 0.');
    return;
  }
  stderr.writeln('Dead source files: ${deadFiles.length}.');
  stderr.writeln(
    'Reachable archived source files: ${reachableArchivedFiles.length}.',
  );
  for (final deadFile in deadFiles) {
    stderr.writeln('  $deadFile');
  }
  for (final file in reachableArchivedFiles) {
    stderr.writeln('  Archived source reachable from main.dart: $file');
  }
  exitCode = 1;
}
