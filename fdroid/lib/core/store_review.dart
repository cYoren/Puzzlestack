/// The F-Droid build has no store review SDK. The recipe copies this file over
/// `lib/core/store_review.dart`; asking for a review is always unavailable.
class StoreReview {
  StoreReview();

  Future<bool> isAvailable() async => false;

  Future<void> requestReview() async {}
}
