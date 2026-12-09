import 'dart:io';

import 'static_guardrails.dart';

void main() {
  final violations = findImportBoundaryViolations(Directory('lib'));
  if (violations.isEmpty) {
    stdout.writeln('Import boundaries: 0 violations.');
    return;
  }
  stderr.writeln('Import boundaries: ${violations.length} violations.');
  for (final violation in violations) {
    stderr.writeln('  $violation');
  }
  exitCode = 1;
}
