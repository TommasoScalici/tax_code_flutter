import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared/services/telemetry_consent_service.dart';
import 'package:tax_code_flutter/core/theme/app_colors.dart';
import 'package:tax_code_flutter/core/theme/app_dimensions.dart';
import 'package:tax_code_flutter/l10n/l10n.dart';
import 'package:tax_code_flutter/services/info_service.dart';
import 'package:tax_code_flutter/widgets/profile/profile_action_tile.dart';

/// The legal information, privacy diagnostics toggle, and app info entry section.
class ProfileLegalSection extends StatelessWidget {
  /// Callback executed to transition into the App Info sub-view.
  final VoidCallback onOpenAppInfo;

  const ProfileLegalSection({required this.onOpenAppInfo, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final infoService = context.watch<InfoService?>();
    final telemetryConsentService = context.watch<TelemetryConsentService?>();
    final isTelemetryEnabled =
        telemetryConsentService?.isTelemetryEnabled ?? true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileSectionHeader(title: l10n.sectionLegalAndAppInfo.toUpperCase()),
        const SizedBox(height: AppSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: AppRadii.borderCard,
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              FutureBuilder<PackageInfo>(
                future:
                    infoService?.getPackageInfo() ??
                    Future.value(
                      PackageInfo(
                        appName: l10n.appName,
                        packageName: 'tommasoscalici.taxcode',
                        version: '2.0.0',
                        buildNumber: '1',
                      ),
                    ),
                builder: (context, snapshot) {
                  final version = snapshot.data?.version ?? '2.0.0';
                  return ProfileActionTile(
                    key: const Key('profile_app_info_tile'),
                    icon: Icons.info_outline_rounded,
                    iconColor: AppColors.info,
                    iconBgColor: theme.colorScheme.surfaceContainerHigh,
                    title: l10n.appInfoTitle,
                    subtitle: l10n.appInfoSubtitle(version),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      size: AppDimensions.iconMd,
                    ),
                    onTap: onOpenAppInfo,
                  );
                },
              ),
              const ProfileCardDivider(),
              ProfileActionTile(
                key: const Key('profile_telemetry_toggle_tile'),
                icon: Icons.privacy_tip_outlined,
                iconColor: theme.colorScheme.primary,
                iconBgColor: theme.colorScheme.surfaceContainerHigh,
                title: l10n.telemetryToggleTitle,
                subtitle: l10n.telemetryToggleSubtitle,
                trailing: Switch.adaptive(
                  key: const Key('profile_telemetry_switch'),
                  value: isTelemetryEnabled,
                  activeTrackColor: theme.colorScheme.primary,
                  activeThumbColor: theme.colorScheme.onPrimary,
                  onChanged: telemetryConsentService == null
                      ? null
                      : (enabled) {
                          unawaited(
                            telemetryConsentService.setTelemetryEnabled(
                              enabled,
                            ),
                          );
                        },
                ),
                onTap: telemetryConsentService == null
                    ? null
                    : () {
                        unawaited(telemetryConsentService.toggleTelemetry());
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
