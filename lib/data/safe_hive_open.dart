import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import 'damaged_box_copy.dart';
import 'storage_health.dart';

/// Opens [name], or returns null when storage cannot be used. Never throws.
///
/// Hive repairs a damaged file by cutting it off at the first unreadable byte,
/// so its own recovery only runs on a file whose bytes were copied aside first.
/// Without that copy the file stays as it is and the caller runs from memory.
/// Everything but a clean open is reported to the player.
Future<Box<E>?> openHiveBoxSafely<E>(String name) async {
  try {
    return await Hive.openBox<E>(name, crashRecovery: false);
  } catch (error) {
    debugPrint('Hive could not open "$name" cleanly: $error');
  }
  StorageHealth.instance.reportDamaged();
  if (!await keepDamagedBoxFile(name)) return null;
  try {
    return await Hive.openBox<E>(name);
  } on HiveError catch (error) {
    // Damage in the first row: Hive will never read this file again. It moves
    // aside whole, so the player can save progress from here on.
    debugPrint('Hive could not recover "$name": $error');
  } catch (error) {
    // The file system failed, not the file. It may open on the next launch.
    debugPrint('Hive could not open "$name": $error');
    return null;
  }
  if (Hive.isBoxOpen(name) || !await moveDamagedBoxFile(name)) return null;
  try {
    return await Hive.openBox<E>(name);
  } catch (error) {
    debugPrint('Hive could not start "$name" again: $error');
    return null;
  }
}
