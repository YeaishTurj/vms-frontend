import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../models/driver.dart';
import 'app_button.dart';

/// Result returned from [AssignDriverDialog].
class DriverSelectionResult {
  final bool confirmed;
  final String? driverId;

  const DriverSelectionResult({required this.confirmed, this.driverId});
}

/// Searchable modal dialog for picking or unassigning a fleet driver.
class AssignDriverDialog extends StatefulWidget {
  final List<Driver> drivers;
  final String? initialDriverId;
  final String title;
  final String subtitle;
  final bool allowUnassign;

  const AssignDriverDialog({
    super.key,
    required this.drivers,
    this.initialDriverId,
    this.title = 'Assign Driver',
    required this.subtitle,
    this.allowUnassign = true,
  });

  static Future<DriverSelectionResult> show(
    BuildContext context, {
    required List<Driver> drivers,
    String? initialDriverId,
    String title = 'Assign Driver',
    required String subtitle,
    bool allowUnassign = true,
  }) async {
    final result = await showDialog<DriverSelectionResult>(
      context: context,
      builder: (_) => AssignDriverDialog(
        drivers: drivers,
        initialDriverId: initialDriverId,
        title: title,
        subtitle: subtitle,
        allowUnassign: allowUnassign,
      ),
    );
    return result ?? const DriverSelectionResult(confirmed: false);
  }

  @override
  State<AssignDriverDialog> createState() => _AssignDriverDialogState();
}

class _AssignDriverDialogState extends State<AssignDriverDialog> {
  final TextEditingController _searchController = TextEditingController();
  String? _selectedDriverId;

  @override
  void initState() {
    super.initState();
    _selectedDriverId = widget.initialDriverId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Driver> get _filteredDrivers {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.drivers;
    return widget.drivers.where((d) {
      return d.fullName.toLowerCase().contains(query) ||
          d.licenseNumber.toLowerCase().contains(query) ||
          d.phone.toLowerCase().contains(query) ||
          d.status.toLowerCase().contains(query) ||
          (d.assignedVehicleNumber ?? '').toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredDrivers;
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
      ),
      title: Row(
        children: [
          const Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title, style: AppTextStyles.h2),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.subtitle, style: AppTextStyles.subtitle),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: AppTextStyles.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Search driver by name, license, phone, status...',
                  hintStyle: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: hasQuery
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.tableHeaderBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide:
                        const BorderSide(color: AppColors.border, width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(
                      color: AppColors.corporateBlue,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (widget.drivers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No drivers available. Create a driver first in Driver Management.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.subtitle,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (widget.allowUnassign && !hasQuery) ...[
                      _buildUnassignTile(),
                      const SizedBox(height: 6),
                    ],
                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No drivers match your search.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.subtitle,
                        ),
                      )
                    else
                      ...filtered.map(_buildDriverTile),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context)
              .pop(const DriverSelectionResult(confirmed: false)),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: 'Save Assignment',
          icon: Icons.check_rounded,
          onPressed: (!widget.allowUnassign && _selectedDriverId == null)
              ? null
              : () => Navigator.of(context).pop(
                    DriverSelectionResult(
                      confirmed: true,
                      driverId: _selectedDriverId,
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildUnassignTile() {
    final isSelected = _selectedDriverId == null;
    return InkWell(
      onTap: () => setState(() => _selectedDriverId = null),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.actionEditBg : AppColors.softGray,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.corporateBlue : AppColors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.person_off_outlined,
              size: 18,
              color: isSelected ? AppColors.deepBlue : AppColors.gray600,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'No Driver Assigned (Unassign)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded,
                  size: 18, color: AppColors.corporateBlue),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverTile(Driver driver) {
    final isSelected = _selectedDriverId == driver.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => setState(() => _selectedDriverId = driver.id),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.actionEditBg : AppColors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.corporateBlue : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.blueBg,
                child: Text(
                  driver.fullName.isNotEmpty
                      ? driver.fullName[0].toUpperCase()
                      : 'D',
                  style: const TextStyle(
                    color: AppColors.deepBlue,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            driver.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.charcoal,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildStatusBadge(driver.status),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          driver.licenseNumber,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Text(' • ',
                            style: TextStyle(color: AppColors.textMuted)),
                        Flexible(
                          child: Text(
                            driver.phone,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (driver.isAssigned) ...[
                          const Text(' • ',
                              style: TextStyle(color: AppColors.textMuted)),
                          Text(
                            'On ${driver.assignedVehicleNumber}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.deepBlue,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.corporateBlue,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color text;
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        bg = AppColors.greenBg;
        text = AppColors.green;
        break;
      case 'ON_LEAVE':
        bg = AppColors.amberBg;
        text = AppColors.amber;
        break;
      case 'SUSPENDED':
        bg = AppColors.redBg;
        text = AppColors.red;
        break;
      default:
        bg = AppColors.gray100;
        text = AppColors.gray600;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status,
        style: TextStyle(color: text, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}
