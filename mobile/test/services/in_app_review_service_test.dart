import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:logger/logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/services/review_service.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:shared/testing/fake_review_service.dart';
import 'package:shared/testing/fake_telemetry_service.dart';
import 'package:tax_code_flutter/services/in_app_review_service.dart';

class _MockInAppReview extends Mock implements InAppReview {}

class _MockLogger extends Mock implements Logger {}

void main() {
  group('InAppReviewService', () {
    late FakeReviewService reviewService;
    late FakeTelemetryService telemetry;
    late _MockInAppReview mockInAppReview;
    late _MockLogger mockLogger;
    late InAppReviewService service;

    setUp(() {
      reviewService = FakeReviewService();
      telemetry = FakeTelemetryService();
      mockInAppReview = _MockInAppReview();
      mockLogger = _MockLogger();

      service = InAppReviewService(
        reviewService: reviewService,
        logger: mockLogger,
        telemetry: telemetry,
        inAppReview: mockInAppReview,
      );
    });

    test(
      'logs blocked evaluation once per session and skips native call',
      () async {
        reviewService.shouldPrompt = false;
        reviewService.blockingReason = ReviewBlockingReason.insufficientActions;

        await service.maybeRequestReview(triggerSource: 'barcode_close');
        await service.maybeRequestReview(triggerSource: 'copy_code');

        verifyNever(() => mockInAppReview.isAvailable());
        verifyNever(() => mockInAppReview.requestReview());
        expect(telemetry.events.length, 1);
        expect(
          telemetry.events.single.name,
          TelemetryEvents.reviewGateEvaluated,
        );
        expect(telemetry.events.single.parameters?['eligible'], 0);
        expect(
          telemetry.events.single.parameters?['blocking_reason'],
          'insufficientActions',
        );
        expect(
          telemetry.events.single.parameters?['trigger_source'],
          'barcode_close',
        );
      },
    );

    test(
      'requests review when eligible and available, enforcing session cap',
      () async {
        reviewService.shouldPrompt = true;
        reviewService.isLegacyUser = true;
        reviewService.meaningfulActions = 3;
        reviewService.appOpenCount = 4;

        when(() => mockInAppReview.isAvailable()).thenAnswer((_) async => true);
        when(() => mockInAppReview.requestReview()).thenAnswer((_) async {});

        await service.maybeRequestReview(triggerSource: 'barcode_close');
        // Second call in the same session should be ignored.
        await service.maybeRequestReview(triggerSource: 'copy_code');

        verify(() => mockInAppReview.isAvailable()).called(1);
        verify(() => mockInAppReview.requestReview()).called(1);

        final eventNames = telemetry.events.map((e) => e.name).toList();
        expect(eventNames, [
          TelemetryEvents.reviewGateEvaluated,
          TelemetryEvents.reviewPromptRequested,
        ]);
        expect(telemetry.events.last.parameters?['is_legacy'], 1);
        expect(
          telemetry.events.last.parameters?['trigger_source'],
          'barcode_close',
        );
        expect(telemetry.breadcrumbs, isNotEmpty);
      },
    );

    test(
      'logs review_prompt_unavailable when platform review is unavailable',
      () async {
        reviewService.shouldPrompt = true;
        when(
          () => mockInAppReview.isAvailable(),
        ).thenAnswer((_) async => false);

        await service.maybeRequestReview(triggerSource: 'add_contact');

        verify(() => mockInAppReview.isAvailable()).called(1);
        verifyNever(() => mockInAppReview.requestReview());

        final eventNames = telemetry.events.map((e) => e.name).toList();
        expect(eventNames, [
          TelemetryEvents.reviewGateEvaluated,
          TelemetryEvents.reviewPromptUnavailable,
        ]);
      },
    );

    test(
      'logs review_prompt_failed and records Crashlytics error on exception',
      () async {
        reviewService.shouldPrompt = true;
        when(() => mockInAppReview.isAvailable()).thenAnswer((_) async => true);
        when(
          () => mockInAppReview.requestReview(),
        ).thenThrow(StateError('Play Core failure'));

        await service.maybeRequestReview(triggerSource: 'add_contact');

        expect(
          telemetry.events.any(
            (e) => e.name == TelemetryEvents.reviewPromptFailed,
          ),
          isTrue,
        );
        expect(telemetry.errors.length, 1);
        expect(telemetry.errors.single.fatal, isFalse);
        expect(telemetry.errors.single.reason, contains('add_contact'));
      },
    );

    test('openStoreListing logs tap event and reports errors', () async {
      when(
        () => mockInAppReview.openStoreListing(),
      ).thenThrow(Exception('Store unavailable'));

      await service.openStoreListing();

      expect(telemetry.events.map((e) => e.name), [
        TelemetryEvents.reviewStoreListingTapped,
      ]);
      expect(telemetry.errors.length, 1);
    });
  });
}
