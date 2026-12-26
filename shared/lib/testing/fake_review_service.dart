import 'package:shared/services/review_service.dart';

/// Fake implementation of [ReviewService] for testing and previews.
class FakeReviewService implements ReviewService {
  int successfulCalculations = 0;
  int meaningfulActions = 0;
  int appOpenCount = 0;
  int reconciledContactsCount = 0;
  bool isLegacyUser = false;
  bool shouldPrompt = false;
  ReviewBlockingReason blockingReason =
      ReviewBlockingReason.insufficientActions;

  @override
  Future<void> recordFirstLaunchIfNeeded() async {}

  @override
  Future<void> incrementAppOpenCount() async {
    appOpenCount++;
  }

  @override
  Future<bool> recordAppResumeIfNeeded() async {
    appOpenCount++;
    return true;
  }

  @override
  Future<void> incrementSuccessfulCalculations() async {
    successfulCalculations++;
    meaningfulActions++;
  }

  @override
  Future<void> recordMeaningfulAction() async {
    meaningfulActions++;
  }

  @override
  Future<bool> reconcileExistingContacts(int savedContactsCount) async {
    reconciledContactsCount = savedContactsCount;
    if (savedContactsCount > 0 && meaningfulActions == 0) {
      isLegacyUser = true;
      meaningfulActions = savedContactsCount;
      return true;
    }
    return false;
  }

  @override
  Future<void> recordReviewPromptShown() async {}

  @override
  Future<ReviewEligibilityResult> evaluateEligibility() async {
    return ReviewEligibilityResult(
      isEligible: shouldPrompt,
      blockingReason: shouldPrompt ? ReviewBlockingReason.none : blockingReason,
      meaningfulActions: meaningfulActions,
      appOpens: appOpenCount,
      hoursSinceInstall: 72,
      isLegacyUser: isLegacyUser,
    );
  }

  @override
  Future<bool> shouldRequestReview() async => shouldPrompt;
}
