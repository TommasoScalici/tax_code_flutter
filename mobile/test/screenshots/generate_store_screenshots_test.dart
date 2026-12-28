@Tags(['store-assets'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared/models/contact.dart';
import 'package:shared/testing/screenshot_font_loader.dart';
import 'package:shared/testing/test_contact_fixtures.dart';
import 'package:tax_code_flutter/core/theme/app_theme.dart';
import 'package:tax_code_flutter/l10n/app_localizations_setup.dart';
import 'package:tax_code_flutter/widgets/barcode_bottom_sheet.dart';
import 'package:tax_code_flutter/widgets/previews/dashboard_screen_preview.dart';
import 'package:tax_code_flutter/widgets/previews/form_screen_preview.dart';

import 'showcase_canvas.dart';

class _Scenario {
  const _Scenario({
    required this.filename,
    required this.itHeadline,
    required this.itSubtitle,
    required this.enHeadline,
    required this.enSubtitle,
    required this.widgetBuilder,
    this.isDark = false,
  });

  final String filename;
  final String itHeadline;
  final String itSubtitle;
  final String enHeadline;
  final String enSubtitle;
  final Widget Function(Locale locale) widgetBuilder;
  final bool isDark;
}

Widget _buildBarcodeScenario(Locale locale, Contact contact) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: ThemeMode.light,
    locale: locale,
    localizationsDelegates: AppLocalizationsSetup.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background dashboard preview
          Opacity(
            opacity: 0.35,
            child: DashboardScreenPreview(
              locale: locale,
              initialContacts: [contact],
              showToolbar: false,
            ),
          ),
          // Scrim overlay
          const ModalBarrier(dismissible: false, color: Colors.black45),
          // Elevated Barcode Card
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 32,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(28)),
                child: BarcodeBottomSheet(contact: contact),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  final sampleContact = TestContactFixtures.marioRossi;

  final scenarios = [
    _Scenario(
      filename: '01_dashboard_contacts',
      itHeadline: 'Tutti i tuoi codici fiscali, sempre con te',
      itSubtitle:
          'Tessere organizzate, ricerca istantanea e copia con un tocco, anche offline.',
      enHeadline: 'Your Italian tax codes, always with you',
      enSubtitle:
          'Organized cards, instant search, and one-tap copy — fully offline.',
      widgetBuilder: (locale) =>
          DashboardScreenPreview(locale: locale, showToolbar: false),
    ),
    _Scenario(
      filename: '02_barcode_qr',
      itHeadline: 'Tessera sanitaria digitale',
      itSubtitle:
          'Codice a barre Code 128 e QR Code per farmacie e studi medici.',
      enHeadline: 'Digital health card ready to scan',
      enSubtitle:
          'Code 128 barcode and QR code ready for pharmacies and clinics.',
      widgetBuilder: (locale) => _buildBarcodeScenario(locale, sampleContact),
    ),
    _Scenario(
      filename: '03_form_completed',
      itHeadline: 'Calcolo istantaneo con anteprima',
      itSubtitle:
          'Inserisci i dati anagrafici e ottieni subito il codice fiscale.',
      enHeadline: 'Instant calculation with live preview',
      enSubtitle:
          'Enter personal details and see the tax code calculated live.',
      widgetBuilder: (locale) => FormScreenPreview(
        locale: locale,
        initialContact: sampleContact,
        showToolbar: false,
      ),
    ),
    _Scenario(
      filename: '04_ocr_ai',
      itHeadline: 'Scansione documenti con fotocamera IA',
      itSubtitle:
          'Inquadra Tessera Sanitaria o CIE: estrazione automatica in un attimo.',
      enHeadline: 'Smart document scanning with AI camera',
      enSubtitle:
          'Point at a Health Card or CIE: automatic data extraction in seconds.',
      widgetBuilder: (locale) =>
          FormScreenPreview(locale: locale, showToolbar: false),
    ),
    _Scenario(
      filename: '05_dark_mode',
      itHeadline: 'Tema scuro OLED e backup cloud',
      itSubtitle:
          'Design elegante a basso consumo, sincronizzazione sicura e app Wear OS.',
      enHeadline: 'OLED dark theme & secure cloud sync',
      enSubtitle:
          'Battery-friendly dark UI, optional cloud backup, and Wear OS app.',
      isDark: true,
      widgetBuilder: (locale) => DashboardScreenPreview(
        locale: locale,
        isDarkMode: true,
        showToolbar: false,
      ),
    ),
  ];

  final devices = {
    'phoneScreenshots': ShowcaseDeviceSpec.phone,
    'sevenInchScreenshots': ShowcaseDeviceSpec.tablet7,
    'tenInchScreenshots': ShowcaseDeviceSpec.tablet10,
  };

  final locales = {'it-IT': const Locale('it'), 'en-US': const Locale('en')};

  testWidgets('Generate all Google Play Store showcase screenshots', (
    tester,
  ) async {
    await tester.runAsync(ScreenshotFontLoader.loadFonts);

    var totalGenerated = 0;

    for (final localeEntry in locales.entries) {
      final localeKey = localeEntry.key;
      final locale = localeEntry.value;

      for (final deviceEntry in devices.entries) {
        final deviceKey = deviceEntry.key;
        final spec = deviceEntry.value;

        final outputDir = Directory(
          ScreenshotFontLoader.resolveWorkspacePath(
            p.join(
              'distribution',
              'play_store',
              localeKey,
              'images',
              deviceKey,
            ),
          ),
        );
        if (!outputDir.existsSync()) {
          outputDir.createSync(recursive: true);
        }

        // Set device surface size for exact pixel-perfect rendering
        tester.view.physicalSize = Size(spec.canvasWidth, spec.canvasHeight);
        tester.view.devicePixelRatio = 1.0;
        await tester.binding.setSurfaceSize(
          Size(spec.canvasWidth, spec.canvasHeight),
        );

        for (final scenario in scenarios) {
          final isItalian = locale.languageCode == 'it';
          final headline = isItalian
              ? scenario.itHeadline
              : scenario.enHeadline;
          final subtitle = isItalian
              ? scenario.itSubtitle
              : scenario.enSubtitle;

          final repaintKey = GlobalKey();

          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: RepaintBoundary(
                key: repaintKey,
                child: StoreShowcaseCanvas(
                  spec: spec,
                  headline: headline,
                  subtitle: subtitle,
                  isDark: scenario.isDark,
                  child: scenario.widgetBuilder(locale),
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
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    addTearDown(() async {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.binding.setSurfaceSize(null);
    });

    // 2 languages x 3 devices x 5 scenarios = 30 screenshots
    expect(totalGenerated, 30);
  });
}
