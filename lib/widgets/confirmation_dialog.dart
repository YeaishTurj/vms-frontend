import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../models/vehicle.dart';
import 'app_button.dart';

/// Modal dialog for confirming actions or deletions.
class ConfirmationDialog extends StatelessWidget {
  final Vehicle? vehicle;
  final String? title;
  final String? message;
  final String? confirmLabel;
  final bool isDestructive;

  const ConfirmationDialog({
    super.key,
    this.vehicle,
    this.title,
    this.message,
    this.confirmLabel,
    this.isDestructive = true,
  });

  static Future<bool> show(
    BuildContext context, {
    required Vehicle vehicle,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ConfirmationDialog(vehicle: vehicle),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final dialogTitle = title ?? (v != null ? 'Delete Vehicle' : 'Confirm Action');
    final dialogMessage = message ??
        (v != null
            ? 'Are you sure you want to permanently delete this vehicle from the management system? This action cannot be undone.'
            : 'Are you sure you want to proceed?');
    final buttonLabel = confirmLabel ?? (v != null ? 'Delete Vehicle' : 'Confirm');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title Header with Warning/Info Icon
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDestructive ? AppColors.redBg : AppColors.actionEditBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isDestructive ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                    color: isDestructive ? AppColors.red : AppColors.corporateBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(dialogTitle, style: AppTextStyles.h2),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Message Body
            Text(
              dialogMessage,
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: 16),

            // Optional Vehicle Details Card
            if (v != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.softGray,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Vehicle No: ', style: AppTextStyles.caption),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.plateBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: AppColors.plateBorder,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            v.vehicleNumber,
                            style: const TextStyle(
                              color: AppColors.deepBlue,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Vehicle: ', style: AppTextStyles.caption),
                        Text(
                          '${v.brand} ${v.model} (${v.type})',
                          style: AppTextStyles.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Company: ', style: AppTextStyles.caption),
                        Text(v.company, style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: 'Cancel',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 12),
                AppButton(
                  label: buttonLabel,
                  icon: isDestructive ? Icons.delete_outline_rounded : Icons.check_circle_outline_rounded,
                  variant: isDestructive ? AppButtonVariant.danger : AppButtonVariant.primary,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
