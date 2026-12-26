import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:tax_code_flutter/services/firebase_telemetry_service.dart';

class _MockFirebaseAnalytics extends Mock implements FirebaseAnalytics {}

class _MockFirebaseCrashlytics extends Mock implements FirebaseCrashlytics {}

class _MockLogger extends Mock implements Logger {}

void main() {
  group('FirebaseTelemetryService (mobile)', () {
    late _MockFirebaseAnalytics mockAnalytics;
    late _MockFirebaseCrashlytics mockCrashlytics;
    late _MockLogger mockLogger;
    late FirebaseTelemetryService service;

    setUp(() {
      mockAnalytics = _MockFirebaseAnalytics();
      mockCrashlytics = _MockFirebaseCrashlytics();
      mockLogger = _MockLogger();

      when(
        () => mockAnalytics.setAnalyticsCollectionEnabled(any()),
      ).thenAnswer((_) async {});
      when(
        () => mockCrashlytics.setCrashlyticsCollectionEnabled(any()),
      ).thenAnswer((_) async {});
      when(
        () => mockAnalytics.setUserProperty(
          name: any(named: 'name'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => mockCrashlytics.setCustomKey(any(), any<Object>()),
      ).thenAnswer((_) async {});
      when(
        () => mockAnalytics.logEvent(
          name: any(named: 'name'),
          parameters: any(named: 'parameters'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => mockCrashlytics.recordError(
          any<Object?>(),
          any<StackTrace?>(),
          reason: any<Object?>(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      ).thenAnswer((_) async {});
      when(() => mockCrashlytics.log(any())).thenAnswer((_) async {});

      service = FirebaseTelemetryService(
        analytics: mockAnalytics,
        crashlytics: mockCrashlytics,
        logger: mockLogger,
      );
    });

    test('drops events and errors when collection is disabled', () async {
      await service.logEvent('test_event', parameters: {'k': 'v'});
      await service.recordError(Exception('boom'), StackTrace.current);

      verifyNever(
        () => mockAnalytics.logEvent(
          name: any(named: 'name'),
          parameters: any(named: 'parameters'),
        ),
      );
      verifyNever(
        () => mockCrashlytics.recordError(
          any<Object?>(),
          any<StackTrace?>(),
          reason: any<Object?>(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test(
      'setCollectionEnabled(true) enables both SDKs and sets platform_variant',
      () async {
        await service.setCollectionEnabled(true);

        expect(service.isCollectionEnabled, isTrue);
        verify(
          () => mockAnalytics.setAnalyticsCollectionEnabled(true),
        ).called(1);
        verify(
          () => mockCrashlytics.setCrashlyticsCollectionEnabled(true),
        ).called(1);
        verify(
          () => mockAnalytics.setUserProperty(
            name: TelemetryUserProperties.platformVariant,
            value: 'mobile',
          ),
        ).called(1);
        verify(
          () => mockCrashlytics.setCustomKey(
            TelemetryUserProperties.platformVariant,
            'mobile',
          ),
        ).called(1);
      },
    );

    test('sanitizes boolean parameters to integers before logging', () async {
      await service.setCollectionEnabled(true);

      await service.logEvent(
        TelemetryEvents.taxCodeSaved,
        parameters: {'mode': 'create', 'is_me': true, 'count': 2},
      );

      verify(
        () => mockAnalytics.logEvent(
          name: TelemetryEvents.taxCodeSaved,
          parameters: {'mode': 'create', 'is_me': 1, 'count': 2},
        ),
      ).called(1);
    });

    test(
      'forwards errors and breadcrumbs to Crashlytics when enabled',
      () async {
        await service.setCollectionEnabled(true);
        final error = StateError('unexpected');
        final stack = StackTrace.current;

        await service.logBreadcrumb('opened sheet');
        await service.recordError(error, stack, reason: 'sheet failure');

        verify(() => mockCrashlytics.log('opened sheet')).called(1);
        verify(
          () => mockCrashlytics.recordError(
            error,
            stack,
            reason: 'sheet failure',
          ),
        ).called(1);
      },
    );

    test('never throws when underlying Firebase SDK throws', () async {
      await service.setCollectionEnabled(true);
      when(
        () => mockAnalytics.logEvent(
          name: any(named: 'name'),
          parameters: any(named: 'parameters'),
        ),
      ).thenThrow(Exception('SDK error'));

      await expectLater(
        service.logEvent(TelemetryEvents.barcodeViewed),
        completes,
      );
    });
  });
}
