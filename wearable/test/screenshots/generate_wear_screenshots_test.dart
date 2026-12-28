@Tags(['store-assets'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared/models/birthplace.dart';
import 'package:shared/models/contact.dart';
import 'package:shared/services/auth_service.dart';
import 'package:shared/testing/screenshot_font_loader.dart';
import 'package:tax_code_flutter_wear_os/controllers/contacts_list_controller.dart';
import 'package:tax_code_flutter_wear_os/core/theme/wear_theme.dart';
import 'package:tax_code_flutter_wear_os/l10n/app_localizations_setup.dart';
import 'package:tax_code_flutter_wear_os/screens/auth_gate.dart';
import 'package:tax_code_flutter_wear_os/screens/barcode_page.dart';
import 'package:tax_code_flutter_wear_os/services/native_view_service.dart';
import 'package:tax_code_flutter_wear_os/widgets/contacts_list.dart';
import 'package:tax_code_flutter_wear_os/widgets/wear_time_header.dart';

//--- Mocks ---//

class MockAuthService extends Mock implements AuthService {}

class MockContactsListController extends Mock
    implements ContactsListController {}

class MockNativeViewService extends Mock implements NativeViewService {}

//--- Scenario Definition ---//

class _WearScenario {
  const _WearScenario({required this.filename, required this.widgetBuilder});

  final String filename;
  final Widget Function(Locale locale) widgetBuilder;
}

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  final sampleMarioRossi = Contact(
    id: 'sample-1',
    firstName: 'Mario',
    lastName: 'Rossi',
    gender: 'M',
    taxCode: 'RSSMRA80A01H501U',
    birthPlace: const Birthplace(name: 'Roma', state: 'RM'),
    birthDate: DateTime(1980),
    listIndex: 0,
  );

  final sampleLauraBianchi = Contact(
    id: 'sample-2',
    firstName: 'Laura',
    lastName: 'Bianchi',
    gender: 'F',
    taxCode: 'BNCLRA85M41F205Z',
    birthPlace: const Birthplace(name: 'Milano', state: 'MI'),
    birthDate: DateTime(1985, 8),
    listIndex: 1,
  );

  // Mocks setup
  late MockAuthService mockAuthService;
  late MockContactsListController mockEmptyController;
  late MockContactsListController mockLoadedController;
  late MockNativeViewService mockNativeViewService;

  setUp(() {
    WearTimeHeader.clock = () => DateTime(2026, 1, 1, 9, 41);

    mockAuthService = MockAuthService();
    when(() => mockAuthService.addListener(any())).thenAnswer((_) {});
    when(() => mockAuthService.removeListener(any())).thenAnswer((_) {});
    when(() => mockAuthService.status).thenReturn(AuthStatus.unauthenticated);
    when(() => mockAuthService.isLoading).thenReturn(false);
    when(() => mockAuthService.errorMessage).thenReturn(null);

    mockEmptyController = MockContactsListController();
    when(() => mockEmptyController.addListener(any())).thenAnswer((_) {});
    when(() => mockEmptyController.removeListener(any())).thenAnswer((_) {});
    when(() => mockEmptyController.contacts).thenReturn([]);
    when(() => mockEmptyController.hasContacts).thenReturn(false);
    when(() => mockEmptyController.isLoading).thenReturn(false);
    when(() => mockEmptyController.isDemoMode).thenReturn(false);
    when(() => mockEmptyController.isLaunchingPhoneApp).thenReturn(false);

    mockLoadedController = MockContactsListController();
    when(() => mockLoadedController.addListener(any())).thenAnswer((_) {});
    when(() => mockLoadedController.removeListener(any())).thenAnswer((_) {});
    when(
      () => mockLoadedController.contacts,
    ).thenReturn([sampleMarioRossi, sampleLauraBianchi]);
    when(() => mockLoadedController.hasContacts).thenReturn(true);
    when(() => mockLoadedController.isLoading).thenReturn(false);
    when(() => mockLoadedController.isDemoMode).thenReturn(false);
    when(() => mockLoadedController.isLaunchingPhoneApp).thenReturn(false);

    mockNativeViewService = MockNativeViewService();
    when(
      () => mockNativeViewService.enableHighBrightnessMode(),
    ).thenAnswer((_) async {});
    when(
      () => mockNativeViewService.disableHighBrightnessMode(),
    ).thenAnswer((_) async {});
  });

  tearDown(() {
    WearTimeHeader.clock = DateTime.now;
  });

  final scenarios = [
    // 1) Contacts list (primary showcase screen)
    _WearScenario(
      filename: '01_contacts_list',
      widgetBuilder: (locale) =>
          ChangeNotifierProvider<ContactsListController>.value(
            value: mockLoadedController,
            child: const ContactsList(),
          ),
    ),

    // 2) Barcode Code 128 (1D)
    _WearScenario(
      filename: '02_barcode_code128',
      widgetBuilder: (locale) => Provider<NativeViewService>.value(
        value: mockNativeViewService,
        child: BarcodePage(
          taxCode: sampleMarioRossi.taxCode,
          contact: sampleMarioRossi,
        ),
      ),
    ),

    // 3) Barcode QR Code (2D)
    _WearScenario(
      filename: '03_barcode_qr',
      widgetBuilder: (locale) => Provider<NativeViewService>.value(
        value: mockNativeViewService,
        child: BarcodePage(
          taxCode: sampleMarioRossi.taxCode,
          contact: sampleMarioRossi,
          initialIsQrCode: true,
        ),
      ),
    ),

    // 4) Empty state (companion sync invite)
    _WearScenario(
      filename: '04_empty_state',
      widgetBuilder: (locale) =>
          ChangeNotifierProvider<ContactsListController>.value(
            value: mockEmptyController,
            child: const ContactsList(),
          ),
    ),

    // 5) Welcome / Login screen
    _WearScenario(
      filename: '05_welcome_login',
      widgetBuilder: (locale) => ChangeNotifierProvider<AuthService>.value(
        value: mockAuthService,
        child: const AuthGate(homePage: SizedBox()),
      ),
    ),
  ];

  final locales = {'it-IT': const Locale('it'), 'en-US': const Locale('en')};

  testWidgets(
    'Generate all Google Play Store showcase screenshots for Wear OS',
    (tester) async {
      await tester.runAsync(ScreenshotFontLoader.loadFonts);

      var totalGenerated = 0;
      const canvasDimension = 512.0;
      const logicalDimension = 224.0;

      for (final localeEntry in locales.entries) {
        final localeKey = localeEntry.key;
        final locale = localeEntry.value;

        final outputDir = Directory(
          ScreenshotFontLoader.resolveWorkspacePath(
            p.join(
              'distribution',
              'play_store',
              localeKey,
              'images',
              'wearScreenshots',
            ),
          ),
        );
        if (!outputDir.existsSync()) {
          outputDir.createSync(recursive: true);
        }

        // Set device surface size for exact 1:1 rendering at 512x512
        tester.view.physicalSize = const Size(canvasDimension, canvasDimension);
        tester.view.devicePixelRatio = 1.0;
        await tester.binding.setSurfaceSize(
          const Size(canvasDimension, canvasDimension),
        );

        for (final scenario in scenarios) {
          final repaintKey = GlobalKey();

          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: WearTheme.darkTheme.copyWith(
                textTheme: WearTheme.darkTheme.textTheme.apply(
                  fontFamily: 'Inter',
                ),
                elevatedButtonTheme: ElevatedButtonThemeData(
                  style: WearTheme.darkTheme.elevatedButtonTheme.style
                      ?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(fontFamily: 'Inter'),
                        ),
                      ),
                ),
                outlinedButtonTheme: OutlinedButtonThemeData(
                  style: WearTheme.darkTheme.outlinedButtonTheme.style
                      ?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(fontFamily: 'Inter'),
                        ),
                      ),
                ),
              ),
              locale: locale,
              localizationsDelegates:
                  AppLocalizationsSetup.localizationsDelegates,
              supportedLocales: AppLocalizationsSetup.supportedLocales,
              home: Scaffold(
                backgroundColor: Colors.black,
                body: RepaintBoundary(
                  key: repaintKey,
                  child: Container(
                    width: canvasDimension,
                    height: canvasDimension,
                    color: Colors.black,
                    child: Center(
                      child: ClipOval(
                        child: SizedBox(
                          width: canvasDimension,
                          height: canvasDimension,
                          child: FittedBox(
                            fit: BoxFit.fill,
                            child: SizedBox(
                              width: logicalDimension,
                              height: logicalDimension,
                              child: MediaQuery(
                                data: MediaQueryData(
                                  size: const Size(
                                    logicalDimension,
                                    logicalDimension,
                                  ),
                                  devicePixelRatio:
                                      canvasDimension / logicalDimension,
                                  alwaysUse24HourFormat:
                                      locale.languageCode == 'it',
                                ),
                                child: scenario.widgetBuilder(locale),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.pumpAndSettle();

          await tester.runAsync(() async {
            final boundary =
                repaintKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final byteData = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final bytes = byteData!.buffer.asUint8List();

            final targetFile = File(
              p.join(outputDir.path, '${scenario.filename}.png'),
            );
            await targetFile.writeAsBytes(bytes);

            expect(targetFile.existsSync(), isTrue);
            expect(bytes.length, greaterThan(1000));
            totalGenerated++;
          });
        }
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.binding.setSurfaceSize(null);
      });

      // 2 languages x 5 scenarios = 10 screenshots
      expect(totalGenerated, 10);
    },
  );
}
