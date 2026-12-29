import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';

import 'damaged_box_copy.dart';
import 'storage_health.dart';

/// A box opened without letting Hive silently truncate a damaged file first.
class SafeHiveOpen<E> {
  const SafeHiveOpen(this.box, {required this.damaged});

  final Box<E> box;
  final bool damaged;
}

/// Opens [name] with crash recovery off first. When the file is damaged, the
/// original bytes are copied aside before Hive recovers the readable frames.
Future<SafeHiveOpen<E>> openHiveBoxSafely<E>(String name) async {
  try {
    final Box<E> box = await Hive.openBox<E>(name, crashRecovery: false);
    return SafeHiveOpen<E>(box, damaged: false);
  } catch (error) {
    debugPrint('Hive could not open "$name" cleanly: $error');
    final bool kept = await _preserveBoxFile(name);
    if (!kept) throw error;
    StorageHealth.instance.reportDamaged();
    final Box<E> box = await Hive.openBox<E>(name);
    return SafeHiveOpen<E>(box, damaged: true);
  }
}

Future<bool> _preserveBoxFile(String name) async {
  try {
    final String? home = (Hive as dynamic).homePath as String?;
    if (home == null || home.isEmpty) return false;
    final String? copy =
        await copyDamagedBoxFile(name, '$home/${name.toLowerCase()}.hive');
    return copy != null;
  } catch (_) {
    return false;
  }
}
