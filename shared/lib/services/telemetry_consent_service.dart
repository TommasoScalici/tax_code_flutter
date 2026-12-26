import 'package:flutter/foundation.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the user's persisted privacy preference for anonymous diagnostics
/// and crash reporting (Firebase Analytics + Crashlytics).
///
/// Defaults to enabled (`true`) in release builds while letting the user
/// opt out at any time from the Profile & Settings sheet.
class TelemetryConsentService with ChangeNotifier {
  /// SharedPreferences key storing the user's telemetry consent.
  static const String prefKey = 'telemetry_collection_enabled';

  final SharedPreferencesAsync _prefs;
  final TelemetryService _telemetryService;
  final bool _allowCollectionInCurrentBuild;

  bool _isTelemetryEnabled = true;
  bool _isDisposed = false;

  /// Creates a [TelemetryConsentService].
  ///
  /// When [allowCollectionInCurrentBuild] is `false` (for example in debug
  /// builds), the underlying [TelemetryService] stays disabled even if the
  /// user preference is `true`, so developer sessions do not pollute metrics.
  TelemetryConsentService({
    required SharedPreferencesAsync prefs,
    required TelemetryService telemetryService,
    bool allowCollectionInCurrentBuild = true,
  }) : _prefs = prefs,
       _telemetryService = telemetryService,
       _allowCollectionInCurrentBuild = allowCollectionInCurrentBuild;

  /// The user's saved telemetry preference (independent of debug build guards).
  bool get isTelemetryEnabled => _isTelemetryEnabled;

  /// Whether telemetry is effectively active right now.
  bool get isEffectivelyEnabled =>
      _allowCollectionInCurrentBuild && _isTelemetryEnabled;

  /// Loads the persisted preference and applies it to [TelemetryService].
  Future<void> init() async {
    _isTelemetryEnabled = await _prefs.getBool(prefKey) ?? true;
    await _telemetryService.setCollectionEnabled(isEffectivelyEnabled);
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  /// Updates and persists the user's telemetry preference and immediately
  /// applies it to [TelemetryService].
  Future<void> setTelemetryEnabled(bool enabled) async {
    if (_isTelemetryEnabled == enabled) return;

    // If turning OFF, log the opt-out transition before disabling collection.
    if (!enabled && isEffectivelyEnabled) {
      await _telemetryService.logEvent(
        TelemetryEvents.telemetryConsentChanged,
        parameters: {'enabled': 0},
      );
    }

    _isTelemetryEnabled = enabled;
    await _prefs.setBool(prefKey, enabled);
    await _telemetryService.setCollectionEnabled(isEffectivelyEnabled);

    // If turning ON, log after collection is re-enabled.
    if (enabled && isEffectivelyEnabled) {
      await _telemetryService.logEvent(
        TelemetryEvents.telemetryConsentChanged,
        parameters: {'enabled': 1},
      );
    }

    if (!_isDisposed) {
      notifyListeners();
    }
  }

  /// Toggles the current telemetry consent preference.
  Future<void> toggleTelemetry() async {
    await setTelemetryEnabled(!_isTelemetryEnabled);
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
