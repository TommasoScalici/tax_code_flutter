import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:tax_code_flutter_wear_os/services/firebase_telemetry_service.dart';

class _MockFirebaseAnalytics extends Mock implements FirebaseAnalytics {}

class _MockFirebaseCrashlytics extends Mock implements FirebaseCrashlytics {}

class _MockLogger extends Mock implements Logger {}

void main() {
  group('FirebaseTelemetryService (wearable)', () {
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

      service = FirebaseTelemetryService(
        analytics: mockAnalytics,
        crashlytics: mockCrashlytics,
        logger: mockLogger,
      );
    });

    test('sets wear_os platform_variant when enabled', () async {
      await service.setCollectionEnabled(true);

      verify(
        () => mockAnalytics.setUserProperty(
          name: TelemetryUserProperties.platformVariant,
          value: 'wear_os',
        ),
      ).called(1);
      verify(
        () => mockCrashlytics.setCustomKey(
          TelemetryUserProperties.platformVariant,
          'wear_os',
        ),
      ).called(1);
    });

    test('records Wear events and non-fatal errors when enabled', () async {
      await service.setCollectionEnabled(true);
      final error = Exception('channel fail');
      final stack = StackTrace.current;

      await service.logEvent(
        TelemetryEvents.wearBarcodeViewed,
        parameters: {'format': 'code128'},
      );
      await service.recordError(error, stack, reason: 'wear channel error');

      verify(
        () => mockAnalytics.logEvent(
          name: TelemetryEvents.wearBarcodeViewed,
          parameters: {'format': 'code128'},
        ),
      ).called(1);
      verify(
        () => mockCrashlytics.recordError(
          error,
          stack,
          reason: 'wear channel error',
        ),
      ).called(1);
    });
  });
}
