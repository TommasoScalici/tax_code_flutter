import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/services/telemetry_service.dart';

/// Concrete [TelemetryService] backed by Firebase Analytics and Crashlytics.
///
/// All calls are wrapped in defensive error handling so telemetry failures
/// can never crash or degrade the app experience.
class FirebaseTelemetryService implements TelemetryService {
  final FirebaseAnalytics _analytics;
  final FirebaseCrashlytics _crashlytics;
  final Logger _logger;
  final String _platformVariant;

  bool _isCollectionEnabled = false;

  FirebaseTelemetryService({
    required FirebaseAnalytics analytics,
    required FirebaseCrashlytics crashlytics,
    required Logger logger,
    String platformVariant = 'mobile',
  }) : _analytics = analytics,
       _crashlytics = crashlytics,
       _logger = logger,
       _platformVariant = platformVariant;

  /// Route observer for automatic screen-view tracking in [MaterialApp].
  NavigatorObserver get navigatorObserver =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  @override
  bool get isCollectionEnabled => _isCollectionEnabled;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    _isCollectionEnabled = enabled;
    try {
      await _analytics.setAnalyticsCollectionEnabled(enabled);
      await _crashlytics.setCrashlyticsCollectionEnabled(enabled);
      if (enabled) {
        await _analytics.setUserProperty(
          name: TelemetryUserProperties.platformVariant,
          value: _platformVariant,
        );
        await _crashlytics.setCustomKey(
          TelemetryUserProperties.platformVariant,
          _platformVariant,
        );
      }
    } on Object catch (e, s) {
      _logger.w(
        'Failed to update telemetry collection state',
        error: e,
        stackTrace: s,
      );
    }
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (!_isCollectionEnabled) return;
    try {
      await _analytics.logEvent(
        name: name,
        parameters: _sanitizeParameters(parameters),
      );
    } on Object catch (e, s) {
      _logger.w(
        'Failed to log analytics event: $name',
        error: e,
        stackTrace: s,
      );
    }
  }

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {
    if (!_isCollectionEnabled) return;
    try {
      await _analytics.setUserProperty(name: name, value: value);
    } on Object catch (e, s) {
      _logger.w(
        'Failed to set analytics user property: $name',
        error: e,
        stackTrace: s,
      );
    }
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
    bool fatal = false,
  }) async {
    if (!_isCollectionEnabled) return;
    try {
      await _crashlytics.recordError(
        error,
        stackTrace,
        reason: reason,
        fatal: fatal,
      );
    } on Object catch (e, s) {
      _logger.w('Failed to record Crashlytics error', error: e, stackTrace: s);
    }
  }

  @override
  Future<void> logBreadcrumb(String message) async {
    if (!_isCollectionEnabled) return;
    try {
      await _crashlytics.log(message);
    } on Object catch (e, s) {
      _logger.w(
        'Failed to log Crashlytics breadcrumb',
        error: e,
        stackTrace: s,
      );
    }
  }

  @override
  Future<void> setCustomKey(String key, Object value) async {
    if (!_isCollectionEnabled) return;
    try {
      await _crashlytics.setCustomKey(key, value);
    } on Object catch (e, s) {
      _logger.w('Failed to set Crashlytics key: $key', error: e, stackTrace: s);
    }
  }

  /// Ensures all parameter values conform to Firebase Analytics' `String | num`
  /// requirement (converting `bool` to `1`/`0` and other objects to `String`).
  Map<String, Object>? _sanitizeParameters(Map<String, Object>? parameters) {
    if (parameters == null || parameters.isEmpty) return null;
    return parameters.map((key, value) {
      if (value is String || value is num) {
        return MapEntry(key, value);
      }
      if (value is bool) {
        return MapEntry(key, value ? 1 : 0);
      }
      return MapEntry(key, value.toString());
    });
  }
}
