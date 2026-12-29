import 'package:flutter/foundation.dart';

/// Tells the UI when saved data had to be repaired or could not be read.
///
/// A repair always keeps the damaged row aside before anything replaces it, so
/// the player never loses what could still be recovered. The notice is short,
/// honest and shown once per launch.
class StorageHealth extends ChangeNotifier {
  StorageHealth._();

  static final StorageHealth instance = StorageHealth._();

  bool _damaged = false;

  bool get damaged => _damaged;

  /// A saved row could not be read or was repaired; the player should be told.
  void reportDamaged() {
    if (_damaged) return;
    _damaged = true;
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _damaged = false;
  }
}
