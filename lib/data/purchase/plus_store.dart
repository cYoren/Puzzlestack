import 'package:flutter/foundation.dart';

import '../key_value_store.dart';
import 'plus_entitlement.dart';

/// The Plus row, in storage.
///
/// One row, one key. Nothing else in the app writes it: the controller is the
/// only writer, so "does this device own Plus" can never have two answers.
class PlusStore {
  PlusStore(this._store);

  static const String boxName = 'plus';
  static const String rowKey = 'entitlement';

  final KeyValueStore _store;

  PlusEntitlement read() => PlusEntitlement.fromJson(_store.read(rowKey));

  /// Saves the row and reads it back. True only when both worked, which is the
  /// one answer that allows a purchase to be finished with the store. The rows
  /// are compared as they are stored: a local time in the hour that a clock
  /// change repeats does not survive the round trip as the same instant.
  Future<bool> write(PlusEntitlement entitlement) async {
    try {
      return await _store.write(rowKey, entitlement.toJson()) &&
          mapEquals(read().toJson(), entitlement.toJson());
    } catch (error) {
      debugPrint('The Plus row could not be saved: $error');
      return false;
    }
  }

  /// Removes the row. False when it is still there, or may be after a restart.
  Future<bool> clear() async {
    try {
      return await _store.delete(rowKey) && !read().ownsPlus;
    } catch (error) {
      debugPrint('The Plus row could not be removed: $error');
      return false;
    }
  }
}
