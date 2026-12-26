import 'dart:async';

import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared/services/gemini_service.dart';
import 'package:shared/services/telemetry_service.dart';
import 'package:tax_code_flutter/controllers/camera_page_controller.dart';
import 'package:tax_code_flutter/core/theme/app_colors.dart';
import 'package:tax_code_flutter/core/theme/app_dimensions.dart';
import 'package:tax_code_flutter/l10n/l10n.dart';
import 'package:tax_code_flutter/services/camera_service.dart';
import 'package:tax_code_flutter/services/permission_service.dart';
import 'package:tax_code_flutter/widgets/camera/camera_controls_widget.dart';
import 'package:tax_code_flutter/widgets/camera/camera_preview_overlay.dart';

/// This widget is responsible for creating and providing the [CameraPageController]
/// to the widget tree. Allows optional dependency injection for testing.
class CameraPage extends StatelessWidget {
  const CameraPage({super.key, this.controller});

  final CameraPageController? controller;

  @override
  Widget build(BuildContext context) {
    if (controller != null) {
      return ChangeNotifierProvider<CameraPageController>.value(
        value: controller!,
        child: const _CameraView(),
      );
    }

    return ChangeNotifierProvider<CameraPageController>(
      create: (ctx) {
        final instance = CameraPageController(
          cameraService: ctx.read<CameraService>(),
          geminiService: ctx.read<GeminiService>(),
          permissionService: ctx.read<PermissionService>(),
          logger: ctx.read<Logger>(),
          telemetryService: ctx.read<TelemetryService?>(),
        );
        unawaited(instance.initialize());
        return instance;
      },
      child: const _CameraView(),
    );
  }
}

/// This widget is responsible for building the UI and listening to the controller.
class _CameraView extends StatelessWidget {
  const _CameraView();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CameraPageController>();
    final l10n = context.l10n;
    final isScanning =
        controller.status == CameraStatus.readyToScan ||
        controller.status == CameraStatus.pictureTaken ||
        controller.status == CameraStatus.processing;

    return Scaffold(
      appBar: isScanning
          ? null
          : AppBar(
              title: Text(l10n.takePicture),
              backgroundColor: AppColors.transparent,
              elevation: AppElevation.none,
            ),
      backgroundColor: AppColors.opticalBlack,
      body: _buildBody(context, controller, l10n),
    );
  }

  /// Handles the logic for the main action button (take/confirm picture).
  Future<void> _onMainButtonPressed(
    BuildContext context,
    CameraPageController controller,
    AppLocalizations l10n,
  ) async {
    if (controller.status == CameraStatus.readyToScan) {
      await controller.takePicture();
    } else if (controller.status == CameraStatus.pictureTaken) {
      final scannedData = await controller.confirmAndProcessPicture();

      if (!context.mounted) return;

      if (scannedData != null) {
        Navigator.pop(context, scannedData);
      } else {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                l10n.scanFailedErrorMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onError,
                ),
              ),
              behavior: SnackBarBehavior.floating,
              backgroundColor: colorScheme.error,
            ),
          );
      }
    }
  }

  /// Builds the main body of the widget based on the controller's status.
  Widget _buildBody(
    BuildContext context,
    CameraPageController controller,
    AppLocalizations l10n,
  ) {
    switch (controller.status) {
      case CameraStatus.initializing:
        return const SafeArea(
          child: Center(child: CircularProgressIndicator()),
        );

      case CameraStatus.permissionDenied:
        return SafeArea(
          child: Center(
            child: Padding(
              padding: AppSpacing.paddingXl,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.no_photography,
                    size: AppDimensions.iconHero,
                    color: AppColors.cameraReticleMuted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.cameraPermissionInfo,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.cameraReticle,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.settings),
                    label: Text(l10n.openSettings),
                    onPressed: controller.openAppSettingsHandler,
                  ),
                ],
              ),
            ),
          ),
        );

      case CameraStatus.error:
        return SafeArea(child: Center(child: Text(l10n.genericError)));

      case CameraStatus.readyToScan:
      case CameraStatus.pictureTaken:
      case CameraStatus.processing:
        return _buildCameraView(context, controller, l10n);
    }
  }

  /// Builds the camera preview or the captured image with action buttons.
  Widget _buildCameraView(
    BuildContext context,
    CameraPageController controller,
    AppLocalizations l10n,
  ) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const CameraPreviewOverlay(),
        CameraControlsWidget(
          onMainButtonPressed: () =>
              _onMainButtonPressed(context, controller, l10n),
        ),
      ],
    );
  }
}
