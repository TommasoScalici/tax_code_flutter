import 'package:flutter_test/flutter_test.dart';
import 'package:shared/services/review_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InMemorySharedPreferencesAsync extends Fake
    implements SharedPreferencesAsync {
  final Map<String, Object> _store = {};

  @override
  Future<int?> getInt(String key, {Set<String>? allowList}) async =>
      _store[key] as int?;

  @override
  Future<void> setInt(String key, int value) async {
    _store[key] = value;
  }

  @override
  Future<bool?> getBool(String key, {Set<String>? allowList}) async =>
      _store[key] as bool?;

  @override
  Future<void> setBool(String key, bool value) async {
    _store[key] = value;
  }
}

void main() {
  group('ReviewService', () {
    late InMemorySharedPreferencesAsync prefs;
    late DateTime currentTime;
    late ReviewService reviewService;

    setUp(() {
      prefs = InMemorySharedPreferencesAsync();
      currentTime = DateTime(2026, 12, 26, 12);
      reviewService = ReviewService(prefs: prefs, now: () => currentTime);
    });

    group('recordFirstLaunchIfNeeded', () {
      test('sets timestamp when not already set', () async {
        await reviewService.recordFirstLaunchIfNeeded();

        expect(
          await prefs.getInt('review_first_launch'),
          currentTime.millisecondsSinceEpoch,
        );
      });

      test('does not overwrite timestamp when already set', () async {
        await prefs.setInt('review_first_launch', 1000000);

        await reviewService.recordFirstLaunchIfNeeded();

        expect(await prefs.getInt('review_first_launch'), 1000000);
      });
    });

    group('app opens and resume debounce', () {
      test(
        'incrementAppOpenCount increments from 0 and saves session ts',
        () async {
          await reviewService.incrementAppOpenCount();

          expect(await prefs.getInt('review_app_open_count'), 1);
          expect(
            await prefs.getInt('review_last_session'),
            currentTime.millisecondsSinceEpoch,
          );
        },
      );

      test(
        'recordAppResumeIfNeeded ignores resumes within 30 minutes',
        () async {
          await reviewService.incrementAppOpenCount();

          currentTime = currentTime.add(const Duration(minutes: 29));
          final incremented = await reviewService.recordAppResumeIfNeeded();

          expect(incremented, isFalse);
          expect(await prefs.getInt('review_app_open_count'), 1);
        },
      );

      test('recordAppResumeIfNeeded increments after 30 minutes', () async {
        await reviewService.incrementAppOpenCount();

        currentTime = currentTime.add(const Duration(minutes: 30));
        final incremented = await reviewService.recordAppResumeIfNeeded();

        expect(incremented, isTrue);
        expect(await prefs.getInt('review_app_open_count'), 2);
      });
    });

    group('meaningful actions and legacy migration', () {
      test('incrementSuccessfulCalculations updates both counters', () async {
        await reviewService.incrementSuccessfulCalculations();

        expect(await prefs.getInt('review_successful_calculations'), 1);
        expect(await prefs.getInt('review_meaningful_actions'), 1);
      });

      test(
        'recordMeaningfulAction falls back to existing calculations',
        () async {
          await prefs.setInt('review_successful_calculations', 1);

          await reviewService.recordMeaningfulAction();

          expect(await prefs.getInt('review_meaningful_actions'), 2);
        },
      );

      test(
        'reconcileExistingContacts backfills legacy user with saved contacts',
        () async {
          final didReconcile = await reviewService.reconcileExistingContacts(3);

          expect(didReconcile, isTrue);
          expect(await prefs.getBool('review_is_legacy_user'), isTrue);
          expect(await prefs.getInt('review_meaningful_actions'), 3);
          expect(await prefs.getInt('review_first_launch'), isNotNull);
        },
      );

      test(
        'reconcileExistingContacts no-ops when actions already tracked',
        () async {
          await reviewService.incrementSuccessfulCalculations();

          final didReconcile = await reviewService.reconcileExistingContacts(2);

          expect(didReconcile, isFalse);
          expect(await prefs.getBool('review_is_legacy_user'), isNull);
          expect(await prefs.getInt('review_meaningful_actions'), 1);
        },
      );

      test(
        'reconcileExistingContacts no-ops when savedContactsCount is 0',
        () async {
          final didReconcile = await reviewService.reconcileExistingContacts(0);

          expect(didReconcile, isFalse);
          expect(await prefs.getBool('review_is_legacy_user'), isNull);
        },
      );
    });

    group('evaluateEligibility & shouldRequestReview', () {
      test('blocks with insufficientActions when actions < 2', () async {
        await reviewService.recordFirstLaunchIfNeeded();
        await reviewService.incrementAppOpenCount();
        await reviewService.incrementAppOpenCount();
        await reviewService.recordMeaningfulAction();
        currentTime = currentTime.add(const Duration(hours: 72));

        final result = await reviewService.evaluateEligibility();

        expect(result.isEligible, isFalse);
        expect(result.blockingReason, ReviewBlockingReason.insufficientActions);
        expect(await reviewService.shouldRequestReview(), isFalse);
      });

      test('blocks with insufficientOpens when app opens < 2', () async {
        await reviewService.recordFirstLaunchIfNeeded();
        await reviewService.incrementAppOpenCount();
        await reviewService.recordMeaningfulAction();
        await reviewService.recordMeaningfulAction();
        currentTime = currentTime.add(const Duration(hours: 72));

        final result = await reviewService.evaluateEligibility();

        expect(result.isEligible, isFalse);
        expect(result.blockingReason, ReviewBlockingReason.insufficientOpens);
      });

      test('blocks with installTooRecent when new user < 48 hours', () async {
        await reviewService.recordFirstLaunchIfNeeded();
        await reviewService.incrementAppOpenCount();
        await reviewService.incrementAppOpenCount();
        await reviewService.recordMeaningfulAction();
        await reviewService.recordMeaningfulAction();
        currentTime = currentTime.add(const Duration(hours: 47));

        final result = await reviewService.evaluateEligibility();

        expect(result.isEligible, isFalse);
        expect(result.blockingReason, ReviewBlockingReason.installTooRecent);
      });

      test(
        'allows new user once >= 48 hours, >= 2 opens, >= 2 actions',
        () async {
          await reviewService.recordFirstLaunchIfNeeded();
          await reviewService.incrementAppOpenCount();
          await reviewService.incrementAppOpenCount();
          await reviewService.recordMeaningfulAction();
          await reviewService.recordMeaningfulAction();
          currentTime = currentTime.add(const Duration(hours: 48));

          final result = await reviewService.evaluateEligibility();

          expect(result.isEligible, isTrue);
          expect(result.blockingReason, ReviewBlockingReason.none);
          expect(result.isLegacyUser, isFalse);
          expect(await reviewService.shouldRequestReview(), isTrue);
        },
      );

      test(
        'allows legacy user without waiting 48 hours after update',
        () async {
          await reviewService.recordFirstLaunchIfNeeded();
          await reviewService.reconcileExistingContacts(1);
          await reviewService.incrementAppOpenCount();
          await reviewService.incrementAppOpenCount();
          // Single-code legacy user views barcode once -> 2 meaningful actions
          await reviewService.recordMeaningfulAction();

          final result = await reviewService.evaluateEligibility();

          expect(result.isEligible, isTrue);
          expect(result.isLegacyUser, isTrue);
          expect(result.meaningfulActions, 2);
          expect(result.blockingReason, ReviewBlockingReason.none);
        },
      );

      test(
        'blocks with cooldownActive when prompted less than 90 days ago',
        () async {
          await reviewService.recordFirstLaunchIfNeeded();
          await reviewService.incrementAppOpenCount();
          await reviewService.incrementAppOpenCount();
          await reviewService.recordMeaningfulAction();
          await reviewService.recordMeaningfulAction();
          currentTime = currentTime.add(const Duration(days: 5));
          await reviewService.recordReviewPromptShown();

          currentTime = currentTime.add(const Duration(days: 89));
          final result = await reviewService.evaluateEligibility();

          expect(result.isEligible, isFalse);
          expect(result.blockingReason, ReviewBlockingReason.cooldownActive);
          expect(result.daysSinceLastPrompt, 89);
        },
      );

      test('allows again when last prompt was >= 90 days ago', () async {
        await reviewService.recordFirstLaunchIfNeeded();
        await reviewService.incrementAppOpenCount();
        await reviewService.incrementAppOpenCount();
        await reviewService.recordMeaningfulAction();
        await reviewService.recordMeaningfulAction();
        currentTime = currentTime.add(const Duration(days: 5));
        await reviewService.recordReviewPromptShown();

        currentTime = currentTime.add(const Duration(days: 90));
        final result = await reviewService.evaluateEligibility();

        expect(result.isEligible, isTrue);
        expect(result.blockingReason, ReviewBlockingReason.none);
      });
    });
  });
}
