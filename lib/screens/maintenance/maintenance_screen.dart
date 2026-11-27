import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/models/vehicle.dart';
import '../../data/services/api_exception.dart';
import '../../data/services/maintenance_api_service.dart';
import '../../data/services/vehicle_api_service.dart';
import '../../models/maintenance_record.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/empty_state.dart';

/// Screen for tracking vehicle maintenance schedules, repairs, workshops, and expenditures.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  final MaintenanceApiService _maintenanceService = MaintenanceApiService();
  final VehicleApiService _vehicleService = VehicleApiService();
  final TextEditingController _searchController = TextEditingController();

  List<MaintenanceRecord> _records = [];
  List<Vehicle> _vehicles = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedStatusFilter = 'ALL';
  String _selectedTypeFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final recordsFuture = _maintenanceService.getMaintenanceList(page: 0, size: 200);
      final vehiclesFuture = _vehicleService.getVehicles(page: 0, size: 200);

      final results = await Future.wait([recordsFuture, vehiclesFuture]);
      if (mounted) {
        setState(() {
          _records = results[0] as List<MaintenanceRecord>;
          _vehicles = (results[1] as dynamic).content as List<Vehicle>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is ApiException ? e.message : 'Failed to load maintenance: $e';
        });
      }
    }
  }

  List<MaintenanceRecord> get _filteredRecords {
    final query = _searchController.text.trim().toLowerCase();
    return _records.where((rec) {
      if (_selectedStatusFilter != 'ALL') {
        if (_selectedStatusFilter == 'IN_PROGRESS' && rec.status != MaintenanceStatus.inProgress) {
          return false;
        }
        if (_selectedStatusFilter == 'COMPLETED' && rec.status != MaintenanceStatus.completed) {
          return false;
        }
        if (_selectedStatusFilter == 'SCHEDULED' && rec.status != MaintenanceStatus.scheduled) {
          return false;
        }
      }

      if (_selectedTypeFilter != 'ALL' && rec.maintenanceType != _selectedTypeFilter) {
        return false;
      }

      if (query.isNotEmpty) {
        final matchesVehicle = rec.vehicleNumber.toLowerCase().contains(query);
        final matchesWorkshop = rec.workshop.toLowerCase().contains(query);
        final matchesType = rec.maintenanceType.toLowerCase().contains(query);
        final matchesNotes = (rec.notes ?? '').toLowerCase().contains(query);
        return matchesVehicle || matchesWorkshop || matchesType || matchesNotes;
      }

      return true;
    }).toList();
  }

  void _showFormDialog({MaintenanceRecord? record, String? preselectedVehicleId}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _MaintenanceFormDialog(
        vehicles: _vehicles,
        preselectedVehicleId: preselectedVehicleId,
        existingRecord: record,
        onSaved: () {
          _loadData();
        },
      ),
    );
  }

  Future<void> _confirmDelete(MaintenanceRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: 'Delete Maintenance Record',
        message: 'Are you sure you want to delete this maintenance entry for vehicle ${record.vehicleNumber} at ${record.workshop} (\$${record.cost.toStringAsFixed(2)})?',
        confirmLabel: 'Delete Record',
        isDestructive: true,
      ),
    );

    if (confirmed == true) {
      try {
        await _maintenanceService.deleteMaintenance(record.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Maintenance record deleted successfully.'),
              backgroundColor: AppColors.green,
            ),
          );
          _loadData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete maintenance: ${e is ApiException ? e.message : e}'),
              backgroundColor: AppColors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final filtered = _filteredRecords;

    final totalSpend = _records.fold<double>(0.0, (acc, r) => acc + r.cost);
    final inProgressCount = _records.where((r) => r.status == MaintenanceStatus.inProgress).length;
    final completedCount = _records.where((r) => r.status == MaintenanceStatus.completed).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isMobile),
            const SizedBox(height: 20),
            _buildStatCards(totalSpend, inProgressCount, completedCount),
            const SizedBox(height: 20),
            _buildFilterBar(isMobile),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_errorMessage != null)
              _buildErrorBanner()
            else if (filtered.isEmpty)
              EmptyState(
                title: 'No Maintenance Records Found',
                description: _records.isEmpty
                    ? 'No service records recorded yet. Log periodic maintenance, repairs, or inspections to track fleet servicing.'
                    : 'No maintenance records match your active search or filters.',
                buttonText: _records.isEmpty ? 'Log Maintenance' : 'Clear Filters',
                onActionPressed: _records.isEmpty ? () => _showFormDialog() : () {
                  setState(() {
                    _searchController.clear();
                    _selectedStatusFilter = 'ALL';
                    _selectedTypeFilter = 'ALL';
                  });
                },
              )
            else
              _buildTableCard(filtered, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Fleet Maintenance & Repairs', style: AppTextStyles.h1),
          const SizedBox(height: 4),
          const Text(
            'Record service dates, costs, workshops, and maintain vehicle readiness.',
            style: AppTextStyles.subtitle,
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Log Service',
            icon: Icons.build_circle_rounded,
            variant: AppButtonVariant.primary,
            fullWidth: true,
            onPressed: () => _showFormDialog(),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fleet Maintenance & Repairs', style: AppTextStyles.h1),
            SizedBox(height: 4),
            Text(
              'Record service dates, costs, workshops, and maintain vehicle readiness.',
              style: AppTextStyles.subtitle,
            ),
          ],
        ),
        AppButton(
          label: 'Log Service',
          icon: Icons.build_circle_rounded,
          variant: AppButtonVariant.primary,
          onPressed: () => _showFormDialog(),
        ),
      ],
    );
  }

  Widget _buildStatCards(double totalSpend, int inProgress, int completed) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 800;
        final cardWidth = isDesktop
            ? (constraints.maxWidth - (3 * 16)) / 4
            : (constraints.maxWidth - 16) / 2;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _buildMetricCard(
              title: 'Total Expenditure',
              content: '\$${totalSpend.toStringAsFixed(0)}',
              color: AppColors.primary,
              icon: Icons.attach_money_rounded,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'In Progress Repairs',
              content: inProgress.toString(),
              color: AppColors.amber,
              icon: Icons.engineering_rounded,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'Completed Services',
              content: completed.toString(),
              color: AppColors.green,
              icon: Icons.check_circle_outline_rounded,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'Total Service Events',
              content: _records.length.toString(),
              color: AppColors.charcoal,
              icon: Icons.history_rounded,
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String content,
    required Color color,
    required IconData icon,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  content,
                  style: AppTextStyles.h2.copyWith(color: AppColors.charcoal),
                ),
                Text(
                  title,
                  style: AppTextStyles.caption.copyWith(color: AppColors.gray600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: isMobile ? double.infinity : 280,
            child: AppTextField(
              label: '',
              hint: 'Search vehicle, workshop, notes...',
              controller: _searchController,
              prefixIcon: Icons.search_rounded,
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 180,
            child: AppDropdown<String>(
              label: '',
              value: _selectedStatusFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All Statuses')),
                DropdownMenuItem(value: 'IN_PROGRESS', child: Text('In Progress')),
                DropdownMenuItem(value: 'COMPLETED', child: Text('Completed')),
                DropdownMenuItem(value: 'SCHEDULED', child: Text('Scheduled')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedStatusFilter = val);
              },
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 210,
            child: AppDropdown<String>(
              label: '',
              value: _selectedTypeFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All Service Types')),
                DropdownMenuItem(value: 'SCHEDULED_SERVICE', child: Text('Scheduled Service')),
                DropdownMenuItem(value: 'OIL_CHANGE', child: Text('Oil & Filter Change')),
                DropdownMenuItem(value: 'BRAKE_REPAIR', child: Text('Brake Inspection/Repair')),
                DropdownMenuItem(value: 'TIRE_REPLACEMENT', child: Text('Tire Replacement')),
                DropdownMenuItem(value: 'ENGINE_OVERHAUL', child: Text('Engine Overhaul')),
                DropdownMenuItem(value: 'ELECTRICAL', child: Text('Electrical & Battery')),
                DropdownMenuItem(value: 'GENERAL_INSPECTION', child: Text('General Inspection')),
                DropdownMenuItem(value: 'ACCIDENT_REPAIR', child: Text('Accident / Body Repair')),
                DropdownMenuItem(value: 'OTHER', child: Text('Other')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedTypeFilter = val);
              },
            ),
          ),
          if (_searchController.text.isNotEmpty || _selectedStatusFilter != 'ALL' || _selectedTypeFilter != 'ALL')
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _selectedStatusFilter = 'ALL';
                  _selectedTypeFilter = 'ALL';
                });
              },
              icon: const Icon(Icons.clear_all_rounded, size: 18),
              label: const Text('Reset'),
            ),
        ],
      ),
    );
  }

  Widget _buildTableCard(List<MaintenanceRecord> records, bool isMobile) {
    return Container(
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
            dataRowMinHeight: 52,
            dataRowMaxHeight: 60,
            columns: const [
              DataColumn(label: Text('Vehicle', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Date', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Service Type', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Workshop / Vendor', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Cost', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Status', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Notes', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Actions', style: AppTextStyles.tableHeader)),
            ],
            rows: records.map((r) => _buildDataRow(r)).toList(),
          ),
        ),
      ),
    );
  }

  DataRow _buildDataRow(MaintenanceRecord r) {
    return DataRow(
      cells: [
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_car_filled_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                r.vehicleNumber,
                style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        DataCell(
          Text(
            '${r.maintenanceDate.year}-${r.maintenanceDate.month.toString().padLeft(2, '0')}-${r.maintenanceDate.day.toString().padLeft(2, '0')}',
            style: AppTextStyles.caption,
          ),
        ),
        DataCell(
          Text(_formatServiceType(r.maintenanceType), style: AppTextStyles.bodyText),
        ),
        DataCell(
          Text(r.workshop, style: AppTextStyles.bodyText),
        ),
        DataCell(
          Text(
            '\$${r.cost.toStringAsFixed(2)}',
            style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: r.status.backgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              r.status.label,
              style: TextStyle(color: r.status.color, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ),
        DataCell(
          Text(
            r.notes ?? '—',
            style: AppTextStyles.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 20),
                tooltip: 'Edit Maintenance',
                onPressed: () => _showFormDialog(record: r),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red, size: 20),
                tooltip: 'Delete Record',
                onPressed: () => _confirmDelete(r),
              ),
            ],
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
          TextButton(onPressed: _loadData, child: const Text('Retry')),
        ],
      ),
    );
  }

  String _formatServiceType(String type) {
    switch (type) {
      case 'SCHEDULED_SERVICE':
        return 'Scheduled Service';
      case 'OIL_CHANGE':
        return 'Oil & Filter Change';
      case 'BRAKE_REPAIR':
        return 'Brake Service';
      case 'TIRE_REPLACEMENT':
        return 'Tire Replacement';
      case 'ENGINE_OVERHAUL':
        return 'Engine Overhaul';
      case 'ELECTRICAL':
        return 'Electrical & Battery';
      case 'ACCIDENT_REPAIR':
        return 'Accident / Body Repair';
      case 'GENERAL_INSPECTION':
        return 'General Inspection';
      default:
        return type.replaceAll('_', ' ');
    }
  }
}

/// Dialog for logging or updating maintenance records.
class _MaintenanceFormDialog extends StatefulWidget {
  final List<Vehicle> vehicles;
  final String? preselectedVehicleId;
  final MaintenanceRecord? existingRecord;
  final VoidCallback onSaved;

  const _MaintenanceFormDialog({
    required this.vehicles,
    this.preselectedVehicleId,
    this.existingRecord,
    required this.onSaved,
  });

  @override
  State<_MaintenanceFormDialog> createState() => _MaintenanceFormDialogState();
}

class _MaintenanceFormDialogState extends State<_MaintenanceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final MaintenanceApiService _maintenanceService = MaintenanceApiService();

  String? _selectedVehicleId;
  String _maintenanceType = 'SCHEDULED_SERVICE';
  final TextEditingController _workshopController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  DateTime _serviceDate = DateTime.now();
  String _status = 'COMPLETED';
  bool _isSaving = false;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    final rec = widget.existingRecord;
    if (rec != null) {
      _selectedVehicleId = rec.vehicleId;
      _maintenanceType = rec.maintenanceType;
      _workshopController.text = rec.workshop;
      _costController.text = rec.cost.toString();
      _notesController.text = rec.notes ?? '';
      _serviceDate = rec.maintenanceDate;
      _status = rec.status == MaintenanceStatus.inProgress ? 'IN_PROGRESS' : 'COMPLETED';
    } else {
      if (widget.preselectedVehicleId != null) {
        _selectedVehicleId = widget.preselectedVehicleId;
      } else if (widget.vehicles.isNotEmpty) {
        _selectedVehicleId = widget.vehicles.first.id;
      }
      _workshopController.text = 'Apex Fleet Care Center';
      _costController.text = '250.00';
    }
  }

  @override
  void dispose() {
    _workshopController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _serviceDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _serviceDate = picked);
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null || _selectedVehicleId!.isEmpty) {
      setState(() => _dialogError = 'Please select a vehicle');
      return;
    }

    final cost = double.tryParse(_costController.text.trim()) ?? 0.0;
    if (cost < 0) {
      setState(() => _dialogError = 'Cost must be a positive number');
      return;
    }

    setState(() {
      _isSaving = true;
      _dialogError = null;
    });

    try {
      final record = MaintenanceRecord(
        id: widget.existingRecord?.id ?? '',
        vehicleId: _selectedVehicleId!,
        vehicleNumber: '',
        maintenanceDate: _serviceDate,
        maintenanceType: _maintenanceType,
        cost: cost,
        workshop: _workshopController.text.trim(),
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        status: _status == 'IN_PROGRESS' ? MaintenanceStatus.inProgress : MaintenanceStatus.completed,
      );

      if (widget.existingRecord != null) {
        await _maintenanceService.updateMaintenance(widget.existingRecord!.id, record);
      } else {
        await _maintenanceService.createMaintenance(record);
      }

      if (mounted) {
        Navigator.of(context).pop();
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _dialogError = e is ApiException ? e.message : 'Save failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius)),
      title: Row(
        children: [
          const Icon(Icons.build_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(widget.existingRecord != null ? 'Edit Maintenance Record' : 'Log Maintenance & Service', style: AppTextStyles.h2),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_dialogError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.redBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(_dialogError!, style: const TextStyle(color: AppColors.red)),
                  ),
                ],

                // Vehicle Selector
                if (widget.preselectedVehicleId == null && widget.existingRecord == null) ...[
                  AppDropdown<String>(
                    label: 'Target Vehicle *',
                    value: _selectedVehicleId,
                    items: widget.vehicles
                        .map((v) => DropdownMenuItem(
                              value: v.id,
                              child: Text('${v.vehicleNumber} (${v.brand} ${v.model})'),
                            ))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedVehicleId = val),
                  ),
                  const SizedBox(height: 16),
                ],

                // Service Date & Status
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Service Date *', style: AppTextStyles.label),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.calendar_today_rounded, size: 16),
                            label: Text(
                              '${_serviceDate.year}-${_serviceDate.month.toString().padLeft(2, '0')}-${_serviceDate.day.toString().padLeft(2, '0')}',
                              style: AppTextStyles.bodyText,
                            ),
                            onPressed: _pickDate,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppDropdown<String>(
                        label: 'Service Status *',
                        value: _status,
                        items: const [
                          DropdownMenuItem(value: 'COMPLETED', child: Text('Completed')),
                          DropdownMenuItem(value: 'IN_PROGRESS', child: Text('In Progress')),
                          DropdownMenuItem(value: 'SCHEDULED', child: Text('Scheduled')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _status = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Maintenance Type
                AppDropdown<String>(
                  label: 'Maintenance Type *',
                  value: _maintenanceType,
                  items: const [
                    DropdownMenuItem(value: 'SCHEDULED_SERVICE', child: Text('Scheduled Periodic Service')),
                    DropdownMenuItem(value: 'OIL_CHANGE', child: Text('Oil & Filter Change')),
                    DropdownMenuItem(value: 'BRAKE_REPAIR', child: Text('Brake Pad / Disc Repair')),
                    DropdownMenuItem(value: 'TIRE_REPLACEMENT', child: Text('Tire Replacement / Alignment')),
                    DropdownMenuItem(value: 'ENGINE_OVERHAUL', child: Text('Engine Diagnostics / Overhaul')),
                    DropdownMenuItem(value: 'ELECTRICAL', child: Text('Electrical & Battery Service')),
                    DropdownMenuItem(value: 'GENERAL_INSPECTION', child: Text('General Safety Inspection')),
                    DropdownMenuItem(value: 'ACCIDENT_REPAIR', child: Text('Accident & Bodywork Repair')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Other Service')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _maintenanceType = val);
                  },
                ),
                const SizedBox(height: 16),

                // Workshop & Cost
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        label: 'Workshop / Vendor *',
                        hint: 'e.g. Apex Fleet Service, Bosch Car',
                        controller: _workshopController,
                        validator: (val) => val == null || val.trim().isEmpty ? 'Workshop is required' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: AppTextField(
                        label: 'Cost (\$) *',
                        hint: '0.00',
                        controller: _costController,
                        prefixIcon: Icons.attach_money_rounded,
                        keyboardType: TextInputType.number,
                        validator: (val) => val == null || val.trim().isEmpty ? 'Cost required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Notes
                AppTextField(
                  label: 'Work Description & Notes',
                  hint: 'Summary of parts replaced, mechanic notes, warranty info...',
                  controller: _notesController,
                  maxLines: 2,
                ),

                if (_status == 'IN_PROGRESS') ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amberBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.amber.withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: AppColors.amber, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Active repairs automatically update vehicle status to MAINTENANCE.',
                            style: TextStyle(fontSize: 12, color: AppColors.charcoal),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: widget.existingRecord != null ? 'Update Record' : 'Save Service',
          icon: Icons.check_circle_rounded,
          isLoading: _isSaving,
          onPressed: _handleSave,
        ),
      ],
    );
  }
}
