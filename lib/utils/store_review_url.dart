import 'package:flutter/foundation.dart';

String get storeReviewUrl =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
    ? 'https://apps.apple.com/app/id6833566126?action=write-review'
    : 'https://play.google.com/store/apps/details?id=com.medhub.puzzlestack';
