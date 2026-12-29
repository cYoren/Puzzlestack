import 'dart:io';

import 'package:hive_ce/hive.dart';

File? _boxFile(String name) {
  final String? home = (Hive as dynamic).homePath as String?;
  if (home == null || home.isEmpty) return null;
  return File('$home${Platform.pathSeparator}${name.toLowerCase()}.hive');
}

String _asidePath(File file) =>
    '${file.path}.damaged-${DateTime.now().microsecondsSinceEpoch}';

/// Copies the file of box [name] aside, and answers whether the copy is on
/// disk. Nothing may repair or replace the file before this answers true.
Future<bool> keepDamagedBoxFile(String name) async {
  try {
    final File? file = _boxFile(name);
    if (file == null || !await file.exists()) return false;
    final File copy = await file.copy(_asidePath(file));
    return await copy.length() == await file.length();
  } catch (_) {
    return false;
  }
}

/// Moves the file of box [name] aside, so that a new one can start.
Future<bool> moveDamagedBoxFile(String name) async {
  try {
    final File? file = _boxFile(name);
    if (file == null) return false;
    await file.rename(_asidePath(file));
    return true;
  } catch (_) {
    return false;
  }
}

/// Deletes every file kept aside for box [name]. Only the full reset asks for
/// this: a player who deletes their data means the copies too.
Future<bool> deleteDamagedBoxFiles(String name) async {
  try {
    final File? file = _boxFile(name);
    if (file == null || !await file.parent.exists()) return true;
    await for (final FileSystemEntity entry in file.parent.list()) {
      if (entry is File && entry.path.startsWith('${file.path}.damaged-')) {
        await entry.delete();
      }
    }
    return true;
  } catch (_) {
    return false;
  }
}
