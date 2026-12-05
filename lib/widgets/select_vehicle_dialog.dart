import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../data/models/vehicle.dart';
import 'app_button.dart';
import 'status_badge.dart';

/// Result returned from [SelectVehicleDialog].
class VehicleSelectionResult {
  final bool confirmed;
  final String? vehicleId;

  const VehicleSelectionResult({required this.confirmed, this.vehicleId});
}

/// Searchable modal dialog for picking a target fleet vehicle.
class SelectVehicleDialog extends StatefulWidget {
  final List<Vehicle> vehicles;
  final String? initialVehicleId;
  final String title;
  final String subtitle;

  const SelectVehicleDialog({
    super.key,
    required this.vehicles,
    this.initialVehicleId,
    this.title = 'Select Target Vehicle',
    this.subtitle = 'Search and choose a fleet vehicle:',
  });

  static Future<VehicleSelectionResult> show(
    BuildContext context, {
    required List<Vehicle> vehicles,
    String? initialVehicleId,
    String title = 'Select Target Vehicle',
    String subtitle = 'Search and choose a fleet vehicle:',
  }) async {
    final result = await showDialog<VehicleSelectionResult>(
      context: context,
      builder: (_) => SelectVehicleDialog(
        vehicles: vehicles,
        initialVehicleId: initialVehicleId,
        title: title,
        subtitle: subtitle,
      ),
    );
    return result ?? const VehicleSelectionResult(confirmed: false);
  }

  @override
  State<SelectVehicleDialog> createState() => _SelectVehicleDialogState();
}

class _SelectVehicleDialogState extends State<SelectVehicleDialog> {
  final TextEditingController _searchController = TextEditingController();
  String? _selectedVehicleId;

  @override
  void initState() {
    super.initState();
    _selectedVehicleId = widget.initialVehicleId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Vehicle> get _filteredVehicles {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.vehicles;
    return widget.vehicles.where((v) {
      return v.vehicleNumber.toLowerCase().contains(query) ||
          v.brand.toLowerCase().contains(query) ||
          v.model.toLowerCase().contains(query) ||
          v.company.toLowerCase().contains(query) ||
          v.type.toLowerCase().contains(query) ||
          (v.driverName ?? '').toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredVehicles;
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
      ),
      title: Row(
        children: [
          const Icon(Icons.directions_car_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.title, style: AppTextStyles.h2)),
        ],
      ),
      content: SizedBox(
        width: 520,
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
                  hintText:
                      'Search by vehicle number, brand, model, company, type...',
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
            if (widget.vehicles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No vehicles registered yet.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.subtitle,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: filtered.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No vehicles match your search.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.subtitle,
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, index) =>
                            _buildVehicleTile(filtered[index]),
                      ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context)
              .pop(const VehicleSelectionResult(confirmed: false)),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: 'Select Vehicle',
          icon: Icons.check_rounded,
          onPressed: _selectedVehicleId == null
              ? null
              : () => Navigator.of(context).pop(
                    VehicleSelectionResult(
                      confirmed: true,
                      vehicleId: _selectedVehicleId,
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildVehicleTile(Vehicle vehicle) {
    final isSelected = _selectedVehicleId == vehicle.id;
    return InkWell(
      onTap: () => setState(() => _selectedVehicleId = vehicle.id),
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.plateBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.plateBorder),
              ),
              child: Text(
                vehicle.vehicleNumber,
                style: const TextStyle(
                  color: AppColors.deepBlue,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${vehicle.brand} ${vehicle.model}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.charcoal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${vehicle.type} • ${vehicle.company}${vehicle.driverName != null ? ' • ${vehicle.driverName}' : ''}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(status: vehicle.status),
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
    );
  }
}

/// Clickable form field that displays the selected vehicle and opens
/// [SelectVehicleDialog] with search when tapped.
class SearchableVehicleField extends StatelessWidget {
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final ValueChanged<String> onSelected;
  final String label;

  const SearchableVehicleField({
    super.key,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.onSelected,
    this.label = 'Target Vehicle *',
  });

  @override
  Widget build(BuildContext context) {
    Vehicle? selected;
    for (final v in vehicles) {
      if (v.id == selectedVehicleId) {
        selected = v;
        break;
      }
    }

    final displayLabel = selected != null
        ? '${selected.vehicleNumber} (${selected.brand} ${selected.model} • ${selected.type})'
        : 'Tap to search & select a vehicle...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.fieldLabel),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            final result = await SelectVehicleDialog.show(
              context,
              vehicles: vehicles,
              initialVehicleId: selectedVehicleId,
            );
            if (result.confirmed && result.vehicleId != null) {
              onSelected(result.vehicleId!);
            }
          },
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border, width: 1),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.directions_car_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayLabel,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: selected == null
                          ? AppColors.textSecondary
                          : AppColors.charcoal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
