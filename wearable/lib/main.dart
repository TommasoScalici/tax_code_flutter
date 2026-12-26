import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/adapters.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared/hive_registrar.g.dart';
import 'package:shared/services/telemetry_consent_service.dart';
import 'package:shared/utils/app_bootstrap.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tax_code_flutter_wear_os/core/providers.dart';
import 'package:tax_code_flutter_wear_os/core/theme/wear_theme.dart';
import 'package:tax_code_flutter_wear_os/firebase_options.dart';
import 'package:tax_code_flutter_wear_os/l10n/app_localizations.dart';
import 'package:tax_code_flutter_wear_os/l10n/app_localizations_setup.dart';
import 'package:tax_code_flutter_wear_os/screens/auth_gate.dart';
import 'package:tax_code_flutter_wear_os/screens/barcode_page.dart';
import 'package:tax_code_flutter_wear_os/services/firebase_telemetry_service.dart';

const bool _enableTelemetryDebug = bool.fromEnvironment(
  'ENABLE_TELEMETRY_DEBUG',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await Hive.initFlutter();
  Hive.registerAdapters();

  final logger = Logger();
  final sharedPreferences = SharedPreferencesAsync();
  final telemetryService = FirebaseTelemetryService(
    analytics: FirebaseAnalytics.instance,
    crashlytics: FirebaseCrashlytics.instance,
    logger: logger,
  );
  const allowTelemetryInBuild = !kDebugMode || _enableTelemetryDebug;
  final telemetryConsentService = TelemetryConsentService(
    prefs: sharedPreferences,
    telemetryService: telemetryService,
    allowCollectionInCurrentBuild: allowTelemetryInBuild,
  );

  await configureApp(
    logger: logger,
    configure: () async {
      const appCheckProvider = kDebugMode
          ? AndroidDebugProvider()
          : AndroidPlayIntegrityProvider();
      await FirebaseAppCheck.instance.activate(
        providerAndroid: appCheckProvider,
      );

      await telemetryConsentService.init();

      if (allowTelemetryInBuild) {
        FlutterError.onError = (details) {
          if (telemetryService.isCollectionEnabled) {
            unawaited(
              FirebaseCrashlytics.instance.recordFlutterFatalError(details),
            );
          } else {
            FlutterError.presentError(details);
          }
        };

        PlatformDispatcher.instance.onError = (error, stack) {
          if (telemetryService.isCollectionEnabled) {
            unawaited(
              FirebaseCrashlytics.instance.recordError(
                error,
                stack,
                fatal: true,
              ),
            );
          }
          return true;
        };
      }
    },
  );

  runApp(
    MultiProvider(
      providers: getAppProviders(
        logger: logger,
        sharedPreferences: sharedPreferences,
        telemetryService: telemetryService,
        telemetryConsentService: telemetryConsentService,
      ),
      child: TaxCodeApp(
        navigatorObservers: [telemetryService.navigatorObserver],
      ),
    ),
  );
}

class TaxCodeApp extends StatelessWidget {
  final List<NavigatorObserver> navigatorObservers;

  const TaxCodeApp({super.key, this.navigatorObservers = const []});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      localizationsDelegates: AppLocalizationsSetup.localizationsDelegates,
      supportedLocales: AppLocalizationsSetup.supportedLocales,
      theme: WearTheme.darkTheme,
      navigatorObservers: navigatorObservers,
      onGenerateRoute: _onGenerateRoute,
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    if (settings.name == null) return null;

    final uri = Uri.parse(settings.name!);

    switch (uri.path) {
      case '/barcode':
        final taxCode = uri.queryParameters['taxCode'];

        if (taxCode != null && taxCode.isNotEmpty) {
          return MaterialPageRoute(
            builder: (_) => BarcodePage(taxCode: taxCode),
            settings: settings,
          );
        }
        break;
    }

    return MaterialPageRoute(builder: (_) => const AuthGate());
  }
}
