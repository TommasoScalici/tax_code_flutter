import 'package:shared/services/telemetry_service.dart';

/// Recorded analytics event entry used by [FakeTelemetryService] in tests.
class RecordedTelemetryEvent {
  final String name;
  final Map<String, Object>? parameters;

  const RecordedTelemetryEvent(this.name, [this.parameters]);
}

/// Recorded error entry used by [FakeTelemetryService] in tests.
class RecordedTelemetryError {
  final Object error;
  final StackTrace stackTrace;
  final String? reason;
  final bool fatal;

  const RecordedTelemetryError(
    this.error,
    this.stackTrace, {
    this.reason,
    this.fatal = false,
  });
}

/// In-memory fake implementation of [TelemetryService] for tests and previews.
class FakeTelemetryService implements TelemetryService {
  bool _collectionEnabled = true;

  final List<RecordedTelemetryEvent> events = [];
  final Map<String, String?> userProperties = {};
  final List<RecordedTelemetryError> errors = [];
  final List<String> breadcrumbs = [];
  final Map<String, Object> customKeys = {};

  @override
  bool get isCollectionEnabled => _collectionEnabled;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    _collectionEnabled = enabled;
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (!_collectionEnabled) return;
    events.add(RecordedTelemetryEvent(name, parameters));
  }

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {
    if (!_collectionEnabled) return;
    userProperties[name] = value;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
    bool fatal = false,
  }) async {
    if (!_collectionEnabled) return;
    errors.add(
      RecordedTelemetryError(error, stackTrace, reason: reason, fatal: fatal),
    );
  }

  @override
  Future<void> logBreadcrumb(String message) async {
    if (!_collectionEnabled) return;
    breadcrumbs.add(message);
  }

  @override
  Future<void> setCustomKey(String key, Object value) async {
    if (!_collectionEnabled) return;
    customKeys[key] = value;
  }

  /// Clears all recorded data between test cases.
  void clear() {
    events.clear();
    userProperties.clear();
    errors.clear();
    breadcrumbs.clear();
    customKeys.clear();
  }
}
