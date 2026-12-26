import 'package:flutter_test/flutter_test.dart';
import 'package:shared/services/telemetry_consent_service.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:shared/testing/fake_telemetry_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryPrefs extends Fake implements SharedPreferencesAsync {
  final Map<String, Object> _store = {};

  @override
  Future<bool?> getBool(String key, {Set<String>? allowList}) async =>
      _store[key] as bool?;

  @override
  Future<void> setBool(String key, bool value) async {
    _store[key] = value;
  }
}

void main() {
  group('telemetryContactsBucket', () {
    test('maps counts to anonymized buckets', () {
      expect(telemetryContactsBucket(0), '0');
      expect(telemetryContactsBucket(1), '1');
      expect(telemetryContactsBucket(2), '2_5');
      expect(telemetryContactsBucket(5), '2_5');
      expect(telemetryContactsBucket(6), '6_plus');
      expect(telemetryContactsBucket(42), '6_plus');
    });
  });

  group('TelemetryConsentService', () {
    late _InMemoryPrefs prefs;
    late FakeTelemetryService telemetry;

    setUp(() {
      prefs = _InMemoryPrefs();
      telemetry = FakeTelemetryService();
    });

    test('defaults to enabled when no preference is stored', () async {
      final service = TelemetryConsentService(
        prefs: prefs,
        telemetryService: telemetry,
      );

      await service.init();

      expect(service.isTelemetryEnabled, isTrue);
      expect(service.isEffectivelyEnabled, isTrue);
      expect(telemetry.isCollectionEnabled, isTrue);
    });

    test('respects persisted opt-out on init', () async {
      await prefs.setBool(TelemetryConsentService.prefKey, false);
      final service = TelemetryConsentService(
        prefs: prefs,
        telemetryService: telemetry,
      );

      await service.init();

      expect(service.isTelemetryEnabled, isFalse);
      expect(service.isEffectivelyEnabled, isFalse);
      expect(telemetry.isCollectionEnabled, isFalse);
    });

    test(
      'keeps collection disabled in debug builds even when user opted in',
      () async {
        final service = TelemetryConsentService(
          prefs: prefs,
          telemetryService: telemetry,
          allowCollectionInCurrentBuild: false,
        );

        await service.init();

        expect(service.isTelemetryEnabled, isTrue);
        expect(service.isEffectivelyEnabled, isFalse);
        expect(telemetry.isCollectionEnabled, isFalse);
      },
    );

    test(
      'setTelemetryEnabled(false) logs transition, persists, and disables collection',
      () async {
        final service = TelemetryConsentService(
          prefs: prefs,
          telemetryService: telemetry,
        );
        await service.init();

        var notifications = 0;
        service.addListener(() => notifications++);

        await service.setTelemetryEnabled(false);

        expect(service.isTelemetryEnabled, isFalse);
        expect(telemetry.isCollectionEnabled, isFalse);
        expect(await prefs.getBool(TelemetryConsentService.prefKey), isFalse);
        expect(notifications, 1);
        expect(telemetry.events.length, 1);
        expect(
          telemetry.events.single.name,
          TelemetryEvents.telemetryConsentChanged,
        );
        expect(telemetry.events.single.parameters, {'enabled': 0});
      },
    );

    test(
      'toggleTelemetry re-enables collection and logs opt-in event',
      () async {
        await prefs.setBool(TelemetryConsentService.prefKey, false);
        final service = TelemetryConsentService(
          prefs: prefs,
          telemetryService: telemetry,
        );
        await service.init();

        await service.toggleTelemetry();

        expect(service.isTelemetryEnabled, isTrue);
        expect(telemetry.isCollectionEnabled, isTrue);
        expect(await prefs.getBool(TelemetryConsentService.prefKey), isTrue);
        expect(telemetry.events.length, 1);
        expect(
          telemetry.events.single.name,
          TelemetryEvents.telemetryConsentChanged,
        );
        expect(telemetry.events.single.parameters, {'enabled': 1});
      },
    );
  });
}
