import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
// Needed by MaterialUiCompatibilityBridge for legacy Material widgets (e.g. reactive_forms).
// ignore: deprecated_member_use, migrate_design_widgets
import 'package:flutter/material.dart' as legacy;
import 'package:flutter/services.dart';
import 'package:hive_ce_flutter/adapters.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared/hive_registrar.g.dart';
import 'package:shared/services/review_service.dart';
import 'package:shared/services/telemetry_consent_service.dart';
import 'package:shared/services/theme_service.dart';
import 'package:shared/utils/app_bootstrap.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tax_code_flutter/core/providers.dart';
import 'package:tax_code_flutter/core/theme/app_theme.dart';
import 'package:tax_code_flutter/firebase_options.dart';
import 'package:tax_code_flutter/l10n/app_localizations_setup.dart';
import 'package:tax_code_flutter/routes.dart';
import 'package:tax_code_flutter/services/firebase_telemetry_service.dart';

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
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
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

  final reviewService = ReviewService(prefs: sharedPreferences);
  unawaited(
    Future.wait([
      reviewService.recordFirstLaunchIfNeeded(),
      reviewService.incrementAppOpenCount(),
    ]).catchError((Object e, StackTrace s) {
      logger.e(
        'Failed to update review service metrics',
        error: e,
        stackTrace: s,
      );
      unawaited(
        telemetryService.recordError(
          e,
          s,
          reason: 'Failed to update review service metrics on startup',
        ),
      );
      return const <void>[];
    }),
  );

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(
    MultiProvider(
      providers: getAppProviders(
        logger: logger,
        sharedPreferences: sharedPreferences,
        reviewService: reviewService,
        telemetryService: telemetryService,
        telemetryConsentService: telemetryConsentService,
      ),
      child: TaxCodeApp(
        navigatorObservers: [telemetryService.navigatorObserver],
      ),
    ),
  );
}

/// The root widget of the application.
final class TaxCodeApp extends StatefulWidget {
  final List<NavigatorObserver> navigatorObservers;

  const TaxCodeApp({super.key, this.navigatorObservers = const []});

  @override
  State<TaxCodeApp> createState() => _TaxCodeAppState();
}

class _TaxCodeAppState extends State<TaxCodeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final reviewService = context.read<ReviewService?>();
      if (reviewService != null) {
        unawaited(reviewService.recordAppResumeIfNeeded());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeService = context.watch<ThemeService>();

    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      localizationsDelegates: AppLocalizationsSetup.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: themeService.theme == AppThemeMode.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme,
      // MaterialUiCompatibilityBridge is deprecated by Flutter to denote temporary migration utility.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: legacy.Material(
          type: legacy.MaterialType.transparency,
          child: child,
        ),
      ),
      navigatorObservers: widget.navigatorObservers,
      onGenerateRoute: Routes.generateRoute,
      initialRoute: Routes.home,
    );
  }
}
