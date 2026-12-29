import 'dart:io';

/// Copies a box file aside before a corrupt row is replaced, so the original
/// bytes survive on disk. Returns the copy path, or null when there was no
/// file to copy.
Future<String?> copyDamagedBoxFile(String boxName, String? path) async {
  if (path == null || path.isEmpty) return null;
  try {
    final File source = File(path);
    if (!await source.exists()) return null;
    final String stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String target = '$path.damaged-$stamp';
    await source.copy(target);
    return target;
  } catch (_) {
    return null;
  }
}
