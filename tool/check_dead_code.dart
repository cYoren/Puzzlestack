import 'dart:io';

import 'static_guardrails.dart';

void main() {
  final deadFiles = findDeadFiles(Directory('lib'));
  if (deadFiles.isEmpty) {
    stdout.writeln('Dead source files: 0.');
    return;
  }
  stderr.writeln('Dead source files: ${deadFiles.length}.');
  for (final deadFile in deadFiles) {
    stderr.writeln('  $deadFile');
  }
  exitCode = 1;
}
