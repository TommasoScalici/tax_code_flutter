import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:shared/models/contact.dart';
import 'package:shared/repositories/contact_repository.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:tax_code_flutter_wear_os/services/demo_mode_service.dart';
import 'package:tax_code_flutter_wear_os/services/native_view_service.dart';

class ContactsListController with ChangeNotifier {
  final ContactRepository _contactRepository;
  final DemoModeService _demoModeService;
  final NativeViewService _nativeViewService;
  final Logger _logger;
  final TelemetryService _telemetryService;

  bool _isLaunchingPhoneApp = false;

  bool get isLaunchingPhoneApp => _isLaunchingPhoneApp;
  bool get isDemoMode => _demoModeService.isDemoMode;
  bool get isLoading => !isDemoMode && _contactRepository.isLoading;
  bool get hasContacts => isDemoMode || _contactRepository.contacts.isNotEmpty;
  List<Contact> get contacts =>
      isDemoMode ? _demoModeService.demoContacts : _contactRepository.contacts;

  ContactsListController({
    required ContactRepository contactRepository,
    required DemoModeService demoModeService,
    required NativeViewService nativeViewService,
    required Logger logger,
    TelemetryService? telemetryService,
  }) : _contactRepository = contactRepository,
       _demoModeService = demoModeService,
       _nativeViewService = nativeViewService,
       _logger = logger,
       _telemetryService = telemetryService ?? const NoOpTelemetryService() {
    _contactRepository.addListener(_onContactsChanged);
    _demoModeService.addListener(_onContactsChanged);
  }

  @override
  void dispose() {
    _contactRepository.removeListener(_onContactsChanged);
    _demoModeService.removeListener(_onContactsChanged);
    super.dispose();
  }

  /// Exits demo mode and returns the app to the unauthenticated view.
  void exitDemoMode() {
    _demoModeService.exitDemoMode();
    unawaited(
      _telemetryService.logEvent(
        TelemetryEvents.wearDemoModeToggled,
        parameters: {'enabled': 0},
      ),
    );
  }

  /// Handles the action of launching the companion app on the phone,
  /// updating the loading state for the UI.
  Future<void> launchPhoneApp() async {
    _isLaunchingPhoneApp = true;
    notifyListeners();

    try {
      await _nativeViewService.launchPhoneApp();
      unawaited(
        _telemetryService.logEvent(
          TelemetryEvents.wearLaunchPhoneApp,
          parameters: {'status': 'success'},
        ),
      );
    } on Object catch (e, s) {
      _logger.e('Error launching phone app', error: e, stackTrace: s);
      unawaited(
        _telemetryService.logEvent(
          TelemetryEvents.wearLaunchPhoneApp,
          parameters: {
            'status': 'failed',
            'error_type': e.runtimeType.toString(),
          },
        ),
      );
      unawaited(
        _telemetryService.recordError(
          e,
          s,
          reason: 'Wear launchPhoneApp failed',
        ),
      );
    } finally {
      _isLaunchingPhoneApp = false;
      notifyListeners();
    }
  }

  void _onContactsChanged() {
    if (!isDemoMode && !_contactRepository.isLoading) {
      unawaited(
        _telemetryService.setUserProperty(
          name: TelemetryUserProperties.contactsBucket,
          value: telemetryContactsBucket(_contactRepository.contacts.length),
        ),
      );
    }
    notifyListeners();
  }
}
