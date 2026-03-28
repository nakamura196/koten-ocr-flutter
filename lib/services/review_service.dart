import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages in-app review requests based on OCR success count.
/// Triggers the native review dialog after a configured number of successful OCR sessions.
class ReviewService {
  static final ReviewService shared = ReviewService._();
  ReviewService._();

  static const _keyOcrSuccessCount = 'ocr_success_count';
  static const _keyLastReviewRequestDate = 'last_review_request_date';

  /// Number of successful OCR sessions before requesting a review.
  static const int _reviewThreshold = 3;

  /// Minimum days between review requests.
  static const int _minDaysBetweenRequests = 90;

  /// Record a successful OCR session and request review if appropriate.
  Future<void> recordOCRSuccess() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt(_keyOcrSuccessCount) ?? 0) + 1;
    await prefs.setInt(_keyOcrSuccessCount, count);

    if (count == _reviewThreshold) {
      await _requestReviewIfAppropriate(prefs);
    }
  }

  Future<void> _requestReviewIfAppropriate(SharedPreferences prefs) async {
    // Check minimum interval
    final lastRequest = prefs.getString(_keyLastReviewRequestDate);
    if (lastRequest != null) {
      final lastDate = DateTime.tryParse(lastRequest);
      if (lastDate != null) {
        final daysSince = DateTime.now().difference(lastDate).inDays;
        if (daysSince < _minDaysBetweenRequests) return;
      }
    }

    final inAppReview = InAppReview.instance;
    if (await inAppReview.isAvailable()) {
      debugPrint('ReviewService: Requesting in-app review');
      await inAppReview.requestReview();
      await prefs.setString(
        _keyLastReviewRequestDate,
        DateTime.now().toIso8601String(),
      );
    }
  }
}
