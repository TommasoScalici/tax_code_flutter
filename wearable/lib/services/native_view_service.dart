import 'dart:async';

import 'package:flutter/services.dart';
import 'package:logger/logger.dart';
import 'package:shared/services/telemetry_service.dart';

abstract interface class NativeViewService {
  Future<void> launchPhoneApp();
  Future<void> enableHighBrightnessMode();
  Future<void> disableHighBrightnessMode();

  factory NativeViewService({
    required Logger logger,
    MethodChannel? platform,
    TelemetryService? telemetryService,
  }) = DefaultNativeViewService;
}

typedef NativeViewServiceAbstract = NativeViewService;

class DefaultNativeViewService implements NativeViewService {
  final MethodChannel _platform;
  final Logger _logger;
  final TelemetryService _telemetryService;

  DefaultNativeViewService({
    required Logger logger,
    MethodChannel? platform,
    TelemetryService? telemetryService,
  }) : _logger = logger,
       _telemetryService = telemetryService ?? const NoOpTelemetryService(),
       _platform =
           platform ??
           const MethodChannel(
             'tommasoscalici.tax_code_flutter_wear_os/channel',
           );

  @override
  Future<void> launchPhoneApp() async {
    try {
      await _platform.invokeMethod<bool>('launchPhoneApp');
    } on PlatformException catch (e, s) {
      _logger.e(
        "Failed to invoke native launchPhoneApp: '${e.message}'.",
        error: e,
        stackTrace: s,
      );
      unawaited(
        _telemetryService.recordError(
          e,
          s,
          reason: 'Wear native launchPhoneApp PlatformException',
        ),
      );
      rethrow;
    }
  }

  /// Enables high brightness mode on the native display.
  @override
  Future<void> enableHighBrightnessMode() async {
    try {
      await _platform.invokeMethod<void>('enableHighBrightnessMode');
    } on PlatformException catch (e, s) {
      _logger.e(
        "Failed to invoke enableHighBrightnessMode: '${e.message}'.",
        error: e,
        stackTrace: s,
      );
      unawaited(
        _telemetryService.recordError(
          e,
          s,
          reason: 'Wear enableHighBrightnessMode PlatformException',
        ),
      );
      rethrow;
    }
  }

  /// Disables high brightness mode on the native display.
  @override
  Future<void> disableHighBrightnessMode() async {
    try {
      await _platform.invokeMethod<void>('disableHighBrightnessMode');
    } on PlatformException catch (e, s) {
      _logger.e(
        "Failed to invoke disableHighBrightnessMode: '${e.message}'.",
        error: e,
        stackTrace: s,
      );
      unawaited(
        _telemetryService.recordError(
          e,
          s,
          reason: 'Wear disableHighBrightnessMode PlatformException',
        ),
      );
      rethrow;
    }
  }
}
