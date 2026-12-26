import 'package:shared_preferences/shared_preferences.dart';

/// Reason why the in-app review eligibility gate blocked a prompt request.
enum ReviewBlockingReason {
  /// All conditions are met and a review prompt can be requested.
  none,

  /// User has not yet completed enough meaningful actions in the app.
  insufficientActions,

  /// User has not opened/resumed the app enough times.
  insufficientOpens,

  /// First launch timestamp has not been recorded yet.
  missingFirstLaunch,

  /// App was installed too recently for a new user.
  installTooRecent,

  /// A review prompt was requested too recently (cooldown active).
  cooldownActive,
}

/// Snapshot of user engagement metrics and eligibility evaluation result.
class ReviewEligibilityResult {
  final bool isEligible;
  final ReviewBlockingReason blockingReason;
  final int meaningfulActions;
  final int appOpens;
  final int hoursSinceInstall;
  final int? daysSinceLastPrompt;
  final bool isLegacyUser;

  const ReviewEligibilityResult({
    required this.isEligible,
    required this.blockingReason,
    required this.meaningfulActions,
    required this.appOpens,
    required this.hoursSinceInstall,
    required this.isLegacyUser,
    this.daysSinceLastPrompt,
  });

  /// Whole days elapsed since first launch.
  int get daysSinceInstall => hoursSinceInstall ~/ 24;
}

/// A service that tracks user engagement milestones and determines
/// whether to show an in-app review prompt.
///
/// Uses [SharedPreferencesAsync] to persist counters and timestamps
/// across sessions. Supports both new users and pre-existing (legacy) users
/// who already had saved contacts before review tracking was introduced.
class ReviewService {
  static const String _keySuccessfulCalculations =
      'review_successful_calculations';
  static const String _keyMeaningfulActions = 'review_meaningful_actions';
  static const String _keyAppOpenCount = 'review_app_open_count';
  static const String _keyFirstLaunchTimestamp = 'review_first_launch';
  static const String _keyLastPromptTimestamp = 'review_last_prompt';
  static const String _keyLastSessionTimestamp = 'review_last_session';
  static const String _keyIsLegacyUser = 'review_is_legacy_user';

  static const int minMeaningfulActions = 2;
  static const int minAppOpens = 2;
  static const int minHoursSinceInstall = 48;
  static const int minDaysBetweenPrompts = 90;
  static const int sessionDebounceMinutes = 30;

  final SharedPreferencesAsync _prefs;
  final DateTime Function() _now;

  ReviewService({
    required SharedPreferencesAsync prefs,
    DateTime Function()? now,
  }) : _prefs = prefs,
       _now = now ?? DateTime.now;

  /// Records the first launch timestamp if it hasn't been set yet.
  /// Should be called once during app startup.
  Future<void> recordFirstLaunchIfNeeded() async {
    final existing = await _prefs.getInt(_keyFirstLaunchTimestamp);
    if (existing == null) {
      await _prefs.setInt(
        _keyFirstLaunchTimestamp,
        _now().millisecondsSinceEpoch,
      );
    }
  }

  /// Increments the app open counter on cold startup and updates the
  /// last session timestamp.
  Future<void> incrementAppOpenCount() async {
    final current = await _prefs.getInt(_keyAppOpenCount) ?? 0;
    await _prefs.setInt(_keyAppOpenCount, current + 1);
    await _prefs.setInt(
      _keyLastSessionTimestamp,
      _now().millisecondsSinceEpoch,
    );
  }

  /// Counts a foreground resume as a new app open if at least
  /// [sessionDebounceMinutes] have elapsed since the last recorded session.
  ///
  /// Returns `true` if the open counter was incremented.
  Future<bool> recordAppResumeIfNeeded() async {
    final now = _now();
    final lastSessionMs = await _prefs.getInt(_keyLastSessionTimestamp);
    if (lastSessionMs != null) {
      final lastSession = DateTime.fromMillisecondsSinceEpoch(lastSessionMs);
      if (now.difference(lastSession).inMinutes < sessionDebounceMinutes) {
        return false;
      }
    }

    await incrementAppOpenCount();
    return true;
  }

  /// Increments the successful tax code calculation counter as well as
  /// the unified meaningful actions counter.
  /// Call after each successful calculation + save.
  Future<void> incrementSuccessfulCalculations() async {
    final currentCalculations =
        await _prefs.getInt(_keySuccessfulCalculations) ?? 0;
    await _prefs.setInt(_keySuccessfulCalculations, currentCalculations + 1);

    final currentMeaningful =
        await _prefs.getInt(_keyMeaningfulActions) ?? currentCalculations;
    await _prefs.setInt(_keyMeaningfulActions, currentMeaningful + 1);
  }

  /// Records a positive, high-value user interaction (e.g. viewing a barcode,
  /// copying a tax code, sharing, or exporting data).
  Future<void> recordMeaningfulAction() async {
    final current = await _readMeaningfulActions();
    await _prefs.setInt(_keyMeaningfulActions, current + 1);
  }

  /// Detects pre-existing (legacy) users who already have saved contacts
  /// from before [ReviewService] tracked actions, backfilling their
  /// meaningful actions count so they are not permanently excluded.
  ///
  /// Should be called once when initial contacts finish loading.
  /// Returns `true` if a legacy backfill was performed.
  Future<bool> reconcileExistingContacts(int savedContactsCount) async {
    if (savedContactsCount <= 0) return false;

    final currentActions = await _readMeaningfulActions();
    if (currentActions > 0) return false;

    await _prefs.setBool(_keyIsLegacyUser, true);
    await _prefs.setInt(_keyMeaningfulActions, savedContactsCount);
    await recordFirstLaunchIfNeeded();
    return true;
  }

  /// Records that a review prompt was requested. Call immediately after
  /// triggering the native review dialog.
  Future<void> recordReviewPromptShown() async {
    await _prefs.setInt(_keyLastPromptTimestamp, _now().millisecondsSinceEpoch);
  }

  /// Evaluates all review eligibility conditions and returns a detailed
  /// [ReviewEligibilityResult] for both gating and analytics diagnostics.
  ///
  /// Conditions (ALL must be true):
  /// - At least [minMeaningfulActions] meaningful actions
  /// - At least [minAppOpens] app opens (cold starts + debounced resumes)
  /// - Either a detected legacy user OR at least [minHoursSinceInstall] hours
  ///   since first launch
  /// - Never prompted before OR at least [minDaysBetweenPrompts] days
  ///   since the last prompt
  Future<ReviewEligibilityResult> evaluateEligibility() async {
    final now = _now();
    final meaningfulActions = await _readMeaningfulActions();
    final appOpens = await _prefs.getInt(_keyAppOpenCount) ?? 0;
    final firstLaunchMs = await _prefs.getInt(_keyFirstLaunchTimestamp);
    final lastPromptMs = await _prefs.getInt(_keyLastPromptTimestamp);
    final isLegacyUser = await _prefs.getBool(_keyIsLegacyUser) ?? false;

    final hoursSinceInstall = firstLaunchMs != null
        ? now
              .difference(DateTime.fromMillisecondsSinceEpoch(firstLaunchMs))
              .inHours
              .clamp(0, 1 << 30)
        : 0;

    final daysSinceLastPrompt = lastPromptMs != null
        ? now
              .difference(DateTime.fromMillisecondsSinceEpoch(lastPromptMs))
              .inDays
        : null;

    ReviewBlockingReason buildBlockedReason() {
      if (meaningfulActions < minMeaningfulActions) {
        return ReviewBlockingReason.insufficientActions;
      }
      if (appOpens < minAppOpens) {
        return ReviewBlockingReason.insufficientOpens;
      }
      if (!isLegacyUser) {
        if (firstLaunchMs == null) {
          return ReviewBlockingReason.missingFirstLaunch;
        }
        if (hoursSinceInstall < minHoursSinceInstall) {
          return ReviewBlockingReason.installTooRecent;
        }
      }
      if (daysSinceLastPrompt != null &&
          daysSinceLastPrompt < minDaysBetweenPrompts) {
        return ReviewBlockingReason.cooldownActive;
      }
      return ReviewBlockingReason.none;
    }

    final blockingReason = buildBlockedReason();

    return ReviewEligibilityResult(
      isEligible: blockingReason == ReviewBlockingReason.none,
      blockingReason: blockingReason,
      meaningfulActions: meaningfulActions,
      appOpens: appOpens,
      hoursSinceInstall: hoursSinceInstall,
      daysSinceLastPrompt: daysSinceLastPrompt,
      isLegacyUser: isLegacyUser,
    );
  }

  /// Convenience wrapper returning whether all review conditions are met.
  Future<bool> shouldRequestReview() async {
    final result = await evaluateEligibility();
    return result.isEligible;
  }

  Future<int> _readMeaningfulActions() async {
    final stored = await _prefs.getInt(_keyMeaningfulActions);
    if (stored != null) return stored;
    return await _prefs.getInt(_keySuccessfulCalculations) ?? 0;
  }
}
