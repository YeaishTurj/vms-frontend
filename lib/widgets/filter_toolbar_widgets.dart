import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';

/// Standardized corporate filter bar container matching VehicleListScreen.
class FilterToolbarCard extends StatelessWidget {
  final List<Widget> children;

  const FilterToolbarCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    );
  }
}

/// Standardized 40px-tall search input matching VehicleListScreen.
class FilterSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool isMobile;
  final double desktopWidth;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const FilterSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.isMobile,
    this.desktopWidth = 300,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: isMobile ? double.infinity : desktopWidth,
      height: 40,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: AppTextStyles.bodyMedium,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 16),
                  tooltip: 'Clear search',
                  onPressed: onClear,
                )
              : null,
          isDense: true,
          filled: true,
          fillColor: AppColors.tableHeaderBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.border, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppColors.corporateBlue, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// Standardized 40px-tall dropdown filter matching VehicleListScreen.
class FilterDropdownBox<T> extends StatelessWidget {
  final T value;
  final IconData icon;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final bool isMobile;

  const FilterDropdownBox({
    super.key,
    required this.value,
    required this.icon,
    required this.items,
    required this.onChanged,
    this.isMobile = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      width: isMobile ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.tableHeaderBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: isMobile ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          if (isMobile)
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: value,
                  isExpanded: true,
                  style: AppTextStyles.bodyMedium,
                  items: items,
                  onChanged: onChanged,
                ),
              ),
            )
          else
            DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                style: AppTextStyles.bodyMedium,
                items: items,
                onChanged: onChanged,
              ),
            ),
        ],
      ),
    );
  }
}

/// Standardized 40px-tall Refresh button aligned horizontally with search & dropdowns.
class FilterRefreshButton extends StatelessWidget {
  final VoidCallback onPressed;

  const FilterRefreshButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.refresh_rounded, size: 16, color: AppColors.deepBlue),
        label: const Text(
          'Refresh',
          style: TextStyle(
            color: AppColors.deepBlue,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.tableHeaderBg,
          side: const BorderSide(color: AppColors.border, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }
}

/// Standardized 40px-tall Clear Filters button matching VehicleListScreen.
class FilterResetButton extends StatelessWidget {
  final VoidCallback onPressed;

  const FilterResetButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.restart_alt_rounded, size: 16, color: AppColors.red),
        label: const Text(
          'Clear Filters',
          style: TextStyle(
            color: AppColors.red,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    );
  }
}
