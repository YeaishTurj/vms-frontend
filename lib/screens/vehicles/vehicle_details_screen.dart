import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/models/vehicle.dart';
import '../../data/services/api_exception.dart';
import '../../data/services/document_api_service.dart';
import '../../data/services/driver_api_service.dart';
import '../../data/services/maintenance_api_service.dart';
import '../../data/services/vehicle_api_service.dart';
import '../../models/driver.dart';
import '../../models/maintenance_record.dart';
import '../../models/vehicle_document.dart';
import '../../routing/app_router.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_badge.dart';

/// Detailed view for a single vehicle, displaying its specifications,
/// assigned driver, documents & expiry tracking, and maintenance history.
class VehicleDetailsScreen extends StatefulWidget {
  final Vehicle? vehicle;

  const VehicleDetailsScreen({super.key, this.vehicle});

  @override
  State<VehicleDetailsScreen> createState() => _VehicleDetailsScreenState();
}

class _VehicleDetailsScreenState extends State<VehicleDetailsScreen>
    with SingleTickerProviderStateMixin {
  final VehicleApiService _vehicleService = VehicleApiService();
  final DriverApiService _driverService = DriverApiService();
  final DocumentApiService _documentService = DocumentApiService();
  final MaintenanceApiService _maintenanceService = MaintenanceApiService();

  late TabController _tabController;
  Vehicle? _vehicle;
  Driver? _driver;
  List<VehicleDocument> _documents = [];
  List<MaintenanceRecord> _maintenanceRecords = [];

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _vehicle = widget.vehicle ?? AppRouter().selectedVehicleForDetails;
    _loadVehicleData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicleData() async {
    final v = _vehicle ?? AppRouter().selectedVehicleForDetails;
    if (v == null || v.id.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final freshVehicle = await _vehicleService.getVehicleById(v.id);
      Driver? driver;
      if (freshVehicle.driverId != null) {
        try {
          driver = await _driverService.getDriverById(freshVehicle.driverId!.toString());
        } catch (_) {}
      }

      final docs = await _documentService.getDocumentsByVehicle(freshVehicle.id);
      final maintenance = await _maintenanceService.getMaintenanceByVehicle(freshVehicle.id);

      if (mounted) {
        setState(() {
          _vehicle = freshVehicle;
          _driver = driver;
          _documents = docs;
          _maintenanceRecords = maintenance;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is ApiException ? e.message : 'Failed to load vehicle details: $e';
        });
      }
    }
  }

  Future<void> _showAssignDriverDialog() async {
    if (_vehicle == null) return;

    try {
      final availableDrivers = await _driverService.getDrivers();
      if (!mounted) return;

      String? selectedDriverId = _vehicle!.driverId != null
          ? _vehicle!.driverId.toString()
          : (availableDrivers.isNotEmpty ? availableDrivers.first.id : null);

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
                ),
                title: const Row(
                  children: [
                    Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Assign Driver to Vehicle', style: AppTextStyles.h2),
                  ],
                ),
                content: SizedBox(
                  width: 440,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select a licensed driver for vehicle ${_vehicle!.vehicleNumber}:',
                        style: AppTextStyles.bodyText,
                      ),
                      const SizedBox(height: 16),
                      if (availableDrivers.isEmpty)
                        const Text('No drivers available. Create a driver first in Driver Management.')
                      else
                        AppDropdown<String>(
                          label: 'Select Driver',
                          value: selectedDriverId,
                          items: availableDrivers.map((d) {
                            return DropdownMenuItem(
                              value: d.id,
                              child: Text('${d.fullName} (${d.licenseNumber}) - ${d.status}'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setDialogState(() => selectedDriverId = val);
                          },
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  AppButton(
                    label: 'Assign Driver',
                    icon: Icons.check_rounded,
                    onPressed: selectedDriverId != null ? () => Navigator.of(context).pop(true) : null,
                  ),
                ],
              );
            },
          );
        },
      );

      if (confirmed == true && selectedDriverId != null) {
        await _vehicleService.assignDriver(_vehicle!.id, selectedDriverId!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Driver assigned successfully.'),
              backgroundColor: AppColors.green,
            ),
          );
          _loadVehicleData();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to assign driver: ${e is ApiException ? e.message : e}'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    }
  }

  Future<void> _unassignDriver() async {
    if (_vehicle == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: 'Unassign Driver',
        message: 'Are you sure you want to unassign driver "${_vehicle!.driverName}" from vehicle ${_vehicle!.vehicleNumber}?',
        confirmLabel: 'Unassign',
        isDestructive: false,
      ),
    );

    if (confirmed == true) {
      try {
        await _vehicleService.unassignDriver(_vehicle!.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Driver unassigned successfully.'),
              backgroundColor: AppColors.green,
            ),
          );
          _loadVehicleData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to unassign driver: ${e is ApiException ? e.message : e}'),
              backgroundColor: AppColors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _vehicle;
    final isMobile = Responsive.isMobile(context);

    if (v == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: EmptyState(
            title: 'Vehicle Not Found',
            description: 'No vehicle was selected to display details.',
            buttonText: 'Back to Vehicles',
            onActionPressed: () => AppRouter().navigateTo(AppScreen.vehicles),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header card
            _buildVehicleHeaderCard(v, isMobile),
            const SizedBox(height: 20),

            // Tab navigation bar
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.primary,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.gray600,
                tabs: [
                  const Tab(
                    icon: Icon(Icons.info_outline_rounded, size: 18),
                    text: 'Overview & Driver',
                  ),
                  Tab(
                    icon: const Icon(Icons.folder_shared_outlined, size: 18),
                    text: 'Documents (${_documents.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.build_circle_outlined, size: 18),
                    text: 'Maintenance (${_maintenanceRecords.length})',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Dynamic Tab Contents
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_errorMessage != null)
              _buildErrorBanner()
            else
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) {
                  switch (_tabController.index) {
                    case 0:
                      return _buildOverviewTab(v, isMobile);
                    case 1:
                      return _buildDocumentsTab(v, isMobile);
                    case 2:
                      return _buildMaintenanceTab(v, isMobile);
                    default:
                      return const SizedBox.shrink();
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleHeaderCard(Vehicle v, bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                onPressed: () => AppRouter().navigateTo(AppScreen.vehicles),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: const Text('Back to Fleet List'),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
              AppButton(
                label: 'Edit Vehicle',
                icon: Icons.edit_outlined,
                variant: AppButtonVariant.secondary,
                onPressed: () => AppRouter().navigateToEditVehicle(v),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.directions_car_filled_rounded,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(v.vehicleNumber, style: AppTextStyles.h1),
                        const SizedBox(width: 12),
                        StatusBadge(status: v.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${v.brand} ${v.model} • ${v.type} • ${v.company}',
                      style: AppTextStyles.subtitle,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(Vehicle v, bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 760;

        return isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _buildSpecsCard(v)),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: _buildDriverCard(v)),
                ],
              )
            : Column(
                children: [
                  _buildSpecsCard(v),
                  const SizedBox(height: 20),
                  _buildDriverCard(v),
                ],
              );
      },
    );
  }

  Widget _buildSpecsCard(Vehicle v) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.dashboard_customize_rounded, color: AppColors.primary, size: 20),
              SizedBox(width: 8),
              Text('Vehicle Specifications', style: AppTextStyles.h2),
            ],
          ),
          const Divider(height: 28),
          _buildSpecRow('Vehicle Number', v.vehicleNumber),
          _buildSpecRow('Brand', v.brand),
          _buildSpecRow('Model', v.model),
          _buildSpecRow('Vehicle Type', v.type),
          _buildSpecRow('Company / Organization', v.company),
          _buildSpecRow('Operational Status', v.status.label),
        ],
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.caption.copyWith(fontSize: 14)),
          Text(value, style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDriverCard(Vehicle v) {
    final driver = _driver;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.badge_rounded, color: AppColors.primary, size: 20),
              SizedBox(width: 8),
              Text('Assigned Driver', style: AppTextStyles.h2),
            ],
          ),
          const Divider(height: 28),
          if (v.driverName != null && v.driverName!.isNotEmpty) ...[
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primary.withOpacity(0.12),
                  child: Text(
                    v.driverName!.substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.driverName!, style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.bold)),
                      if (v.driverLicense != null)
                        Text('License: ${v.driverLicense}', style: AppTextStyles.caption),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (v.driverPhone != null && v.driverPhone!.isNotEmpty)
              _buildSpecRow('Phone', v.driverPhone!),
            if (driver != null) ...[
              _buildSpecRow('Experience', '${driver.experienceYears} Years'),
              _buildSpecRow('Status', driver.status),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Change Driver',
                    icon: Icons.swap_horiz_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: _showAssignDriverDialog,
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: 'Unassign Driver',
                  icon: const Icon(Icons.link_off_rounded, color: AppColors.red),
                  onPressed: _unassignDriver,
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.gray100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.person_off_outlined, color: AppColors.gray600),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'No driver currently assigned to this vehicle.',
                      style: TextStyle(color: AppColors.gray600, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Assign Driver',
              icon: Icons.person_add_rounded,
              fullWidth: true,
              onPressed: _showAssignDriverDialog,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDocumentsTab(Vehicle v, bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Vehicle Registration & Compliance Documents', style: AppTextStyles.h2),
            AppButton(
              label: 'Upload Document',
              icon: Icons.upload_file_rounded,
              onPressed: () => AppRouter().navigateTo(AppScreen.documents),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_documents.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.description_outlined, size: 40, color: AppColors.gray400),
                  const SizedBox(height: 10),
                  const Text('No documents registered for this vehicle.', style: AppTextStyles.subtitle),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Go to Document Hub',
                    icon: Icons.upload_file_rounded,
                    onPressed: () => AppRouter().navigateTo(AppScreen.documents),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(AppColors.gray100),
                  columns: const [
                    DataColumn(label: Text('Type', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Doc #', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Issue Date', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Expiry Date', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Status', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('File', style: AppTextStyles.tableHeader)),
                  ],
                  rows: _documents.map((doc) {
                    return DataRow(
                      cells: [
                        DataCell(Text(doc.documentType.replaceAll('_', ' '), style: AppTextStyles.bodyText)),
                        DataCell(Text(doc.documentNumber ?? '—', style: AppTextStyles.caption)),
                        DataCell(Text(
                          doc.issueDate != null
                              ? '${doc.issueDate!.year}-${doc.issueDate!.month.toString().padLeft(2, '0')}-${doc.issueDate!.day.toString().padLeft(2, '0')}'
                              : '—',
                          style: AppTextStyles.caption,
                        )),
                        DataCell(Text(
                          doc.expiryDate != null
                              ? '${doc.expiryDate!.year}-${doc.expiryDate!.month.toString().padLeft(2, '0')}-${doc.expiryDate!.day.toString().padLeft(2, '0')}'
                              : 'No Expiry',
                          style: AppTextStyles.caption.copyWith(
                            color: doc.expiryStatus == DocumentExpiryStatus.expired
                                ? AppColors.red
                                : (doc.expiryStatus == DocumentExpiryStatus.expiringSoon
                                    ? AppColors.amber
                                    : AppColors.charcoal),
                            fontWeight: FontWeight.bold,
                          ),
                        )),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: doc.expiryStatus.backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              doc.expiryStatus.label,
                              style: TextStyle(color: doc.expiryStatus.color, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(doc.fileName ?? 'None', style: AppTextStyles.caption),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMaintenanceTab(Vehicle v, bool isMobile) {
    final totalSpend = _maintenanceRecords.fold<double>(0.0, (acc, r) => acc + r.cost);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Maintenance & Service History', style: AppTextStyles.h2),
                Text('Total Spend: \$${totalSpend.toStringAsFixed(2)} across ${_maintenanceRecords.length} records', style: AppTextStyles.subtitle),
              ],
            ),
            AppButton(
              label: 'Log Service',
              icon: Icons.build_rounded,
              onPressed: () => AppRouter().navigateTo(AppScreen.maintenance),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_maintenanceRecords.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.build_circle_outlined, size: 40, color: AppColors.gray400),
                  const SizedBox(height: 10),
                  const Text('No maintenance records logged for this vehicle yet.', style: AppTextStyles.subtitle),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Go to Maintenance Hub',
                    icon: Icons.build_rounded,
                    onPressed: () => AppRouter().navigateTo(AppScreen.maintenance),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(AppColors.gray100),
                  columns: const [
                    DataColumn(label: Text('Date', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Type', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Workshop', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Cost', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Status', style: AppTextStyles.tableHeader)),
                    DataColumn(label: Text('Notes', style: AppTextStyles.tableHeader)),
                  ],
                  rows: _maintenanceRecords.map((r) {
                    return DataRow(
                      cells: [
                        DataCell(Text(
                          '${r.maintenanceDate.year}-${r.maintenanceDate.month.toString().padLeft(2, '0')}-${r.maintenanceDate.day.toString().padLeft(2, '0')}',
                          style: AppTextStyles.caption,
                        )),
                        DataCell(Text(r.maintenanceType.replaceAll('_', ' '), style: AppTextStyles.bodyText)),
                        DataCell(Text(r.workshop, style: AppTextStyles.bodyText)),
                        DataCell(Text('\$${r.cost.toStringAsFixed(2)}', style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary))),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: r.status.backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              r.status.label,
                              style: TextStyle(color: r.status.color, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        DataCell(Text(r.notes ?? '—', style: AppTextStyles.caption)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.redBg,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.red.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.red),
          const SizedBox(width: 12),
          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: AppColors.red))),
          TextButton(onPressed: _loadVehicleData, child: const Text('Retry')),
        ],
      ),
    );
  }
}
