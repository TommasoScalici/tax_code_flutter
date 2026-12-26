import 'package:in_app_review/in_app_review.dart';
import 'package:logger/logger.dart';
import 'package:shared/services/review_service.dart';
import 'package:shared/services/telemetry_service.dart';

/// A mobile-only service that wraps [InAppReview] and coordinates
/// with [ReviewService] and [TelemetryService] to decide when to show
/// the native review dialog and diagnose funnel outcomes.
///
/// This service should be called after positive user moments
/// (e.g. successful tax code calculation, barcode sheet close, tax code copy).
class InAppReviewService {
  final InAppReview _inAppReview;
  final ReviewService _reviewService;
  final TelemetryService _telemetry;
  final Logger _logger;

  bool _hasRequestedThisSession = false;
  bool _hasLoggedBlockedThisSession = false;

  InAppReviewService({
    required ReviewService reviewService,
    required Logger logger,
    TelemetryService? telemetry,
    InAppReview? inAppReview,
  }) : _reviewService = reviewService,
       _logger = logger,
       _telemetry = telemetry ?? const NoOpTelemetryService(),
       _inAppReview = inAppReview ?? InAppReview.instance;

  /// Checks whether the review prompt should be shown and, if so,
  /// requests the native in-app review dialog.
  ///
  /// Safe to call after multiple positive moments — enforces at most one
  /// prompt attempt per app session and logs funnel telemetry.
  Future<void> maybeRequestReview({String triggerSource = 'unknown'}) async {
    if (_hasRequestedThisSession) return;

    try {
      final eligibility = await _reviewService.evaluateEligibility();
      final baseParams = <String, Object>{
        'trigger_source': triggerSource,
        'actions_count': eligibility.meaningfulActions,
        'app_opens': eligibility.appOpens,
        'days_since_install': eligibility.daysSinceInstall,
        'is_legacy': eligibility.isLegacyUser ? 1 : 0,
      };

      if (!eligibility.isEligible) {
        if (!_hasLoggedBlockedThisSession) {
          _hasLoggedBlockedThisSession = true;
          await _telemetry.logEvent(
            TelemetryEvents.reviewGateEvaluated,
            parameters: {
              ...baseParams,
              'eligible': 0,
              'blocking_reason': eligibility.blockingReason.name,
            },
          );
        }
        return;
      }

      await _telemetry.logEvent(
        TelemetryEvents.reviewGateEvaluated,
        parameters: {
          ...baseParams,
          'eligible': 1,
          'blocking_reason': ReviewBlockingReason.none.name,
        },
      );

      final isAvailable = await _inAppReview.isAvailable();
      if (!isAvailable) {
        _logger.d('In-app review not available on this device.');
        await _telemetry.logBreadcrumb(
          'In-app review unavailable (trigger=$triggerSource)',
        );
        await _telemetry.logEvent(
          TelemetryEvents.reviewPromptUnavailable,
          parameters: {'trigger_source': triggerSource},
        );
        return;
      }

      _hasRequestedThisSession = true;
      _logger.i('Requesting in-app review (trigger=$triggerSource).');
      await _telemetry.logBreadcrumb(
        'Requesting in-app review (trigger=$triggerSource)',
      );
      await _inAppReview.requestReview();
      await _reviewService.recordReviewPromptShown();
      await _telemetry.logEvent(
        TelemetryEvents.reviewPromptRequested,
        parameters: baseParams,
      );
    } on Object catch (e, s) {
      // Never let a review prompt failure crash the app, but report it so
      // release issues (e.g. Play Core / R8) are immediately visible.
      _logger.w('Failed to request in-app review', error: e, stackTrace: s);
      await _telemetry.logEvent(
        TelemetryEvents.reviewPromptFailed,
        parameters: {
          'trigger_source': triggerSource,
          'error_type': e.runtimeType.toString(),
        },
      );
      await _telemetry.recordError(
        e,
        s,
        reason: 'In-app review request failed ($triggerSource)',
      );
    }
  }

  /// Opens the app's Play Store listing page directly.
  /// Used for the permanent "Rate this app" button.
  Future<void> openStoreListing({String source = 'profile_settings'}) async {
    try {
      await _telemetry.logEvent(
        TelemetryEvents.reviewStoreListingTapped,
        parameters: {'source': source},
      );
      await _inAppReview.openStoreListing();
    } on Object catch (e, s) {
      _logger.w('Failed to open store listing', error: e, stackTrace: s);
      await _telemetry.recordError(
        e,
        s,
        reason: 'Failed to open store listing ($source)',
      );
    }
  }
}
