// reactive_forms still expects Material/InputDecoration/OutlineInputBorder from flutter/material.dart.
// ignore: deprecated_member_use, migrate_design_widgets
import 'package:flutter/material.dart'
    as flutter_material
    show InputDecoration, Material, MaterialType, OutlineInputBorder;
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:tax_code_flutter/core/theme/app_dimensions.dart';

/// A modern text input field designed for the Stitch design system.
///
/// Features an external label with an optional required asterisk, 14px rounded
/// container, theme-aware surface styling, clear visual states (idle, focus, error),
/// and customizable suffix icon and capitalization.
class CustomTextField extends StatelessWidget {
  /// The reactive form control name.
  final String formControlName;

  /// The label displayed above the field.
  final String labelText;

  /// Optional placeholder text shown when the field is empty.
  final String? placeholder;

  /// Whether to display a primary-colored required asterisk next to the label.
  final bool isRequired;

  /// Custom suffix icon widget. Defaults to a subtle person icon.
  final Widget? suffixIcon;

  /// Capitalization behavior for input text. Defaults to [TextCapitalization.words].
  final TextCapitalization textCapitalization;

  /// The keyboard action button to display. Defaults to [TextInputAction.next].
  final TextInputAction textInputAction;

  /// Custom reactive validation error messages.
  final Map<String, ValidationMessageFunction>? validationMessages;

  const CustomTextField({
    super.key,
    required this.formControlName,
    required this.labelText,
    this.placeholder,
    this.isRequired = true,
    this.suffixIcon,
    this.textCapitalization = TextCapitalization.words,
    this.textInputAction = TextInputAction.next,
    this.validationMessages,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final borderColor = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.6 : 0.8,
    );
    final bgColor = isDark
        ? colorScheme.surfaceContainer
        : colorScheme.surfaceContainerLow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top label with optional required asterisk
        Padding(
          padding: AppSpacing.labelPadding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                labelText,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (isRequired) ...[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '*',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Reactive text field
        flutter_material.Material(
          type: flutter_material.MaterialType.transparency,
          child: ReactiveTextField<String>(
            formControlName: formControlName,
            textCapitalization: textCapitalization,
            textInputAction: textInputAction,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            validationMessages: validationMessages,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: AppFontSizes.input,
              color: colorScheme.onSurface,
            ),
            decoration: flutter_material.InputDecoration(
              hintText: placeholder,
              filled: true,
              fillColor: bgColor,
              contentPadding: AppSpacing.paddingField,
              border: flutter_material.OutlineInputBorder(
                borderRadius: AppRadii.borderInput,
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: flutter_material.OutlineInputBorder(
                borderRadius: AppRadii.borderInput,
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: flutter_material.OutlineInputBorder(
                borderRadius: AppRadii.borderInput,
                borderSide: BorderSide(
                  color: colorScheme.primary,
                  width: AppDimensions.borderThick,
                ),
              ),
              errorBorder: flutter_material.OutlineInputBorder(
                borderRadius: AppRadii.borderInput,
                borderSide: BorderSide(color: colorScheme.error),
              ),
              focusedErrorBorder: flutter_material.OutlineInputBorder(
                borderRadius: AppRadii.borderInput,
                borderSide: BorderSide(
                  color: colorScheme.error,
                  width: AppDimensions.borderThick,
                ),
              ),
              suffixIcon:
                  suffixIcon ??
                  Icon(
                    Icons.person_outline_rounded,
                    color: colorScheme.onSurfaceVariant.withValues(
                      alpha: AppOpacity.muted,
                    ),
                    size: AppDimensions.iconMd,
                  ),
            ),
          ),
        ),
      ],
    );
  }
}
