import 'package:in_app_review/in_app_review.dart';

/// The store review prompt, behind one small seam.
///
/// The Play Store build talks to `in_app_review`; the F-Droid build replaces
/// this file with `fdroid/lib/core/store_review.dart`, which never asks a store
/// that is not installed. Callers only see [StoreReview].
class StoreReview {
  StoreReview({InAppReview? api}) : _api = api ?? InAppReview.instance;

  final InAppReview _api;

  Future<bool> isAvailable() => _api.isAvailable();

  Future<void> requestReview() => _api.requestReview();
}
