/// Canonical analytics event names used across mobile and wearable apps.
///
/// Privacy invariant: events and their parameters MUST NEVER include PII
/// (names, surnames, tax codes, birthdates, birthplaces, emails, or UIDs).
abstract final class TelemetryEvents {
  // --- In-App Review Funnel ---
  static const String reviewGateEvaluated = 'review_gate_evaluated';
  static const String reviewPromptRequested = 'review_prompt_requested';
  static const String reviewPromptUnavailable = 'review_prompt_unavailable';
  static const String reviewPromptFailed = 'review_prompt_failed';
  static const String reviewStoreListingTapped = 'review_store_listing_tapped';

  // --- Core Mobile Product Events ---
  static const String taxCodeSaved = 'tax_code_saved';
  static const String taxCodeCopied = 'tax_code_copied';
  static const String barcodeViewed = 'barcode_viewed';
  static const String contactShared = 'contact_shared';
  static const String dataExported = 'data_exported';
  static const String ocrScanCompleted = 'ocr_scan_completed';
  static const String ocrCameraError = 'ocr_camera_error';
  static const String cloudSyncToggled = 'cloud_sync_toggled';
  static const String telemetryConsentChanged = 'telemetry_consent_changed';

  // --- Core Wearable Product Events ---
  static const String wearBarcodeViewed = 'wear_barcode_viewed';
  static const String wearBarcodeFormatToggled = 'wear_barcode_format_toggled';
  static const String wearLaunchPhoneApp = 'wear_launch_phone_app';
  static const String wearDemoModeToggled = 'wear_demo_mode_toggled';
}

/// Canonical analytics user property names (zero PII).
abstract final class TelemetryUserProperties {
  static const String authMode = 'auth_mode';
  static const String syncEnabled = 'sync_enabled';
  static const String contactsBucket = 'contacts_bucket';
  static const String themeMode = 'theme_mode';
  static const String platformVariant = 'platform_variant';
}

/// Converts a contact count into an anonymized bucket for analytics.
String telemetryContactsBucket(int count) {
  if (count <= 0) return '0';
  if (count == 1) return '1';
  if (count <= 5) return '2_5';
  return '6_plus';
}

/// Unified, privacy-first telemetry abstraction combining Analytics events
/// and Crashlytics non-fatal diagnostics without coupling `shared` to Firebase
/// platform plugins.
abstract interface class TelemetryService {
  /// Whether telemetry collection is currently enabled.
  bool get isCollectionEnabled;

  /// Enables or disables analytics and crash reporting collection.
  Future<void> setCollectionEnabled(bool enabled);

  /// Logs an anonymous analytics event with non-PII [parameters].
  Future<void> logEvent(String name, {Map<String, Object>? parameters});

  /// Sets an anonymous user property (must never contain PII).
  Future<void> setUserProperty({required String name, required String? value});

  /// Records a non-fatal (or fatal) error with stack trace for diagnostics.
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
    bool fatal = false,
  });

  /// Adds a lightweight diagnostic breadcrumb for Crashlytics reports.
  Future<void> logBreadcrumb(String message);

  /// Attaches a non-PII custom diagnostic key/value to crash reports.
  Future<void> setCustomKey(String key, Object value);
}

/// No-op [TelemetryService] implementation used as a safe fallback when
/// telemetry is unavailable (e.g. headless previews or tests).
class NoOpTelemetryService implements TelemetryService {
  const NoOpTelemetryService();

  @override
  bool get isCollectionEnabled => false;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? reason,
    bool fatal = false,
  }) async {}

  @override
  Future<void> logBreadcrumb(String message) async {}

  @override
  Future<void> setCustomKey(String key, Object value) async {}
}
