import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Writes the export beside the player's downloads or documents when the
/// platform share sheet cannot carry a file. Answers whether the file is on
/// disk and reads back the same text.
Future<bool> saveExportFile(String json, String fileName) async {
  try {
    final Directory? downloads = await getDownloadsDirectory();
    final Directory dir = downloads ?? await getApplicationDocumentsDirectory();
    final File file = File('${dir.path}/$fileName');
    await file.writeAsString(json, flush: true);
    return await file.exists() && await file.readAsString() == json;
  } catch (_) {
    return false;
  }
}
