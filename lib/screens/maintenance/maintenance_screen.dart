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
import '../../widgets/table_pagination_footer.dart';

/// Screen for tracking vehicle maintenance schedules, repairs, workshops, and expenditures.
/// Supports search, status/type filtering, and pagination matching Vehicle List UI.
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

  int _currentPage = 0;
  int _rowsPerPage = 8;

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
      final recordsFuture =
          _maintenanceService.getMaintenanceList(page: 0, size: 200);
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
          _errorMessage = e is ApiException
              ? e.message
              : 'Failed to load maintenance: $e';
        });
      }
    }
  }

  List<MaintenanceRecord> get _filteredRecords {
    final query = _searchController.text.trim().toLowerCase();
    return _records.where((rec) {
      if (_selectedStatusFilter != 'ALL') {
        if (_selectedStatusFilter == 'IN_PROGRESS' &&
            rec.status != MaintenanceStatus.inProgress) {
          return false;
        }
        if (_selectedStatusFilter == 'COMPLETED' &&
            rec.status != MaintenanceStatus.completed) {
          return false;
        }
        if (_selectedStatusFilter == 'SCHEDULED' &&
            rec.status != MaintenanceStatus.scheduled) {
          return false;
        }
        if (_selectedStatusFilter == 'CANCELLED' &&
            rec.status != MaintenanceStatus.cancelled) {
          return false;
        }
      }

      if (_selectedTypeFilter != 'ALL' &&
          rec.maintenanceType.toUpperCase() !=
              _selectedTypeFilter.toUpperCase()) {
        return false;
      }

      if (query.isNotEmpty) {
        final matchesVehicle = rec.vehicleNumber.toLowerCase().contains(query);
        final matchesWorkshop = rec.workshop.toLowerCase().contains(query);
        final matchesType = rec.maintenanceType.toLowerCase().contains(query);
        final matchesFormattedType = MaintenanceRecord.formatType(rec.maintenanceType)
            .toLowerCase()
            .contains(query);
        final matchesNotes = (rec.notes ?? '').toLowerCase().contains(query);
        return matchesVehicle ||
            matchesWorkshop ||
            matchesType ||
            matchesFormattedType ||
            matchesNotes;
      }

      return true;
    }).toList();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedStatusFilter = 'ALL';
      _selectedTypeFilter = 'ALL';
      _currentPage = 0;
    });
  }

  void _showFormDialog(
      {MaintenanceRecord? record, String? preselectedVehicleId}) {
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
        message:
            'Are you sure you want to delete this maintenance entry for vehicle ${record.vehicleNumber} at ${record.workshop} (\$${record.cost.toStringAsFixed(2)})?',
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
              content: Text(
                  'Failed to delete maintenance: ${e is ApiException ? e.message : e}'),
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
    final hasActiveFilters = _searchController.text.trim().isNotEmpty ||
        _selectedStatusFilter != 'ALL' ||
        _selectedTypeFilter != 'ALL';

    final totalFiltered = filtered.length;
    final totalPages = (totalFiltered / _rowsPerPage).ceil();
    final safeTotalPages = totalPages > 0 ? totalPages : 1;
    final safeCurrentPage = _currentPage.clamp(0, safeTotalPages - 1);

    final startIndex = safeCurrentPage * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage).clamp(0, totalFiltered);
    final pagedList = startIndex < totalFiltered
        ? filtered.sublist(startIndex, endIndex)
        : <MaintenanceRecord>[];

    final totalSpend = _records.fold<double>(0.0, (acc, r) => acc + r.cost);
    final inProgressCount =
        _records.where((r) => r.status == MaintenanceStatus.inProgress).length;
    final completedCount =
        _records.where((r) => r.status == MaintenanceStatus.completed).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isMobile, totalFiltered, hasActiveFilters),
            const SizedBox(height: 20),
            _buildStatCards(totalSpend, inProgressCount, completedCount),
            const SizedBox(height: 20),
            _buildFilterBar(isMobile, hasActiveFilters),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius:
                    BorderRadius.circular(AppConstants.cardBorderRadius),
                border: Border.all(color: AppColors.border, width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x08000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: _buildCardContent(
                pagedList: pagedList,
                totalFiltered: totalFiltered,
                safeCurrentPage: safeCurrentPage,
                safeTotalPages: safeTotalPages,
                startIndex: startIndex,
                endIndex: endIndex,
                hasActiveFilters: hasActiveFilters,
                isMobile: isMobile,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardContent({
    required List<MaintenanceRecord> pagedList,
    required int totalFiltered,
    required int safeCurrentPage,
    required int safeTotalPages,
    required int startIndex,
    required int endIndex,
    required bool hasActiveFilters,
    required bool isMobile,
  }) {
    if (_isLoading && _records.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(color: AppColors.corporateBlue),
        ),
      );
    }

    if (_errorMessage != null && _records.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: _buildErrorBanner(),
      );
    }

    if (totalFiltered == 0) {
      return EmptyState(
        icon: Icons.build_circle_outlined,
        title: 'No Maintenance Records Found',
        description: _records.isEmpty
            ? 'No service records recorded yet. Log periodic maintenance, repairs, or inspections to track fleet servicing.'
            : 'No maintenance records match your active search or filters.',
        buttonText: _records.isEmpty ? 'Log Maintenance' : 'Clear Filters',
        onActionPressed:
            _records.isEmpty ? () => _showFormDialog() : _clearFilters,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isLoading)
          const LinearProgressIndicator(
            color: AppColors.corporateBlue,
            backgroundColor: AppColors.tableHeaderBg,
            minHeight: 2,
          ),
        _buildTableContent(pagedList),
        const Divider(color: AppColors.border, height: 1),
        TablePaginationFooter(
          totalElements: totalFiltered,
          currentPage: safeCurrentPage,
          totalPages: safeTotalPages,
          startIndex: startIndex,
          endIndex: endIndex,
          rowsPerPage: _rowsPerPage,
          itemLabel: 'records',
          isMobile: isMobile,
          onPrevious: safeCurrentPage > 0
              ? () => setState(() => _currentPage = safeCurrentPage - 1)
              : null,
          onNext: safeCurrentPage < safeTotalPages - 1
              ? () => setState(() => _currentPage = safeCurrentPage + 1)
              : null,
          onRowsPerPageChanged: (newSize) {
            if (newSize != null) {
              setState(() {
                _rowsPerPage = newSize;
                _currentPage = 0;
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildHeader(
      bool isMobile, int totalFiltered, bool hasActiveFilters) {
    final badgeText = hasActiveFilters
        ? '$totalFiltered of ${_records.length} Records'
        : '${_records.length} Records';

    final titleSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Fleet Maintenance & Repairs', style: AppTextStyles.h1),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.blueBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.blue.withOpacity(0.3)),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: AppColors.blue,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Record service dates, costs, workshops, and maintain vehicle readiness.',
          style: AppTextStyles.subtitle,
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleSection,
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
        Expanded(child: titleSection),
        const SizedBox(width: 16),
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
                  style:
                      AppTextStyles.caption.copyWith(color: AppColors.gray600),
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

  Widget _buildFilterBar(bool isMobile, bool hasActiveFilters) {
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
              onChanged: (_) => setState(() => _currentPage = 0),
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 180,
            child: AppDropdown<String>(
              label: '',
              value: _selectedStatusFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All Statuses')),
                DropdownMenuItem(
                    value: 'IN_PROGRESS', child: Text('In Progress')),
                DropdownMenuItem(value: 'COMPLETED', child: Text('Completed')),
                DropdownMenuItem(value: 'SCHEDULED', child: Text('Scheduled')),
                DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedStatusFilter = val;
                    _currentPage = 0;
                  });
                }
              },
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 220,
            child: AppDropdown<String>(
              label: '',
              value: _selectedTypeFilter,
              items: [
                const DropdownMenuItem(
                    value: 'ALL', child: Text('All Service Types')),
                ...MaintenanceRecord.commonTypes.map(
                  (type) => DropdownMenuItem(
                    value: type,
                    child: Text(MaintenanceRecord.formatType(type)),
                  ),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedTypeFilter = val;
                    _currentPage = 0;
                  });
                }
              },
            ),
          ),
          if (hasActiveFilters)
            TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.clear_all_rounded, size: 18),
              label: const Text('Reset Filters'),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh'),
            onPressed: _loadData,
          ),
        ],
      ),
    );
  }

  Widget _buildTableContent(List<MaintenanceRecord> records) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth:
                  constraints.maxWidth < 920 ? 920 : constraints.maxWidth,
            ),
            child: DataTable(
              headingRowColor:
                  MaterialStateProperty.all(AppColors.tableHeaderBg),
              dataRowColor: MaterialStateProperty.resolveWith((states) {
                if (states.contains(MaterialState.hovered)) {
                  return AppColors.tableHeaderBg;
                }
                return AppColors.white;
              }),
              headingRowHeight: 48,
              dataRowMinHeight: 54,
              dataRowMaxHeight: 62,
              horizontalMargin: 16,
              columnSpacing: 18,
              dividerThickness: 1,
              columns: const [
                DataColumn(
                    label: Text('VEHICLE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('DATE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('SERVICE TYPE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('WORKSHOP / VENDOR',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('COST',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('STATUS',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('NOTES',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('ACTIONS',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
              ],
              rows: records.map((r) => _buildDataRow(r)).toList(),
            ),
          ),
        );
      },
    );
  }

  DataRow _buildDataRow(MaintenanceRecord r) {
    return DataRow(
      cells: [
        DataCell(_buildVehicleNumberBadge(r.vehicleNumber)),
        DataCell(
          Text(
            '${r.maintenanceDate.year}-${r.maintenanceDate.month.toString().padLeft(2, '0')}-${r.maintenanceDate.day.toString().padLeft(2, '0')}',
            style: AppTextStyles.tableCell,
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              MaintenanceRecord.formatType(r.maintenanceType),
              style: const TextStyle(
                color: AppColors.charcoal,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        DataCell(
          Text(r.workshop, style: AppTextStyles.bodyText),
        ),
        DataCell(
          Text(
            '\$${r.cost.toStringAsFixed(2)}',
            style: AppTextStyles.bodyText.copyWith(
                fontWeight: FontWeight.bold, color: AppColors.deepBlue),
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
              style: TextStyle(
                  color: r.status.color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12),
            ),
          ),
        ),
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              r.notes ?? '—',
              style: AppTextStyles.tableCell,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildActionButton(
                icon: Icons.edit_outlined,
                tooltip: 'Edit Maintenance',
                color: AppColors.corporateBlue,
                bgColor: AppColors.actionEditBg,
                borderColor: AppColors.actionEditBorder,
                onTap: () => _showFormDialog(record: r),
              ),
              const SizedBox(width: 6),
              _buildActionButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete Record',
                color: AppColors.red,
                bgColor: AppColors.actionDeleteBg,
                borderColor: AppColors.actionDeleteBorder,
                onTap: () => _confirmDelete(r),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleNumberBadge(String vehicleNumber) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.plateBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.plateBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.directions_car_rounded,
            size: 14,
            color: AppColors.deepBlue,
          ),
          const SizedBox(width: 6),
          Text(
            vehicleNumber,
            style: const TextStyle(
              color: AppColors.deepBlue,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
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
          Expanded(
              child: Text(_errorMessage!,
                  style: const TextStyle(color: AppColors.red))),
          TextButton(onPressed: _loadData, child: const Text('Retry')),
        ],
      ),
    );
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
      _maintenanceType =
          MaintenanceRecord.commonTypes.contains(rec.maintenanceType)
              ? rec.maintenanceType
              : 'OTHER';
      _workshopController.text = rec.workshop;
      _costController.text = rec.cost.toString();
      _notesController.text = rec.notes ?? '';
      _serviceDate = rec.maintenanceDate;
      _status = rec.apiStatus;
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
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        status: MaintenanceStatus.fromString(_status),
      );

      if (widget.existingRecord != null) {
        await _maintenanceService.updateMaintenance(
            widget.existingRecord!.id, record);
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
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius)),
      title: Row(
        children: [
          const Icon(Icons.build_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(
              widget.existingRecord != null
                  ? 'Edit Maintenance Record'
                  : 'Log Maintenance & Service',
              style: AppTextStyles.h2),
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
                    child: Text(_dialogError!,
                        style: const TextStyle(color: AppColors.red)),
                  ),
                ],
                if (widget.preselectedVehicleId == null &&
                    widget.existingRecord == null) ...[
                  AppDropdown<String>(
                    label: 'Target Vehicle *',
                    value: _selectedVehicleId,
                    items: widget.vehicles
                        .map((v) => DropdownMenuItem(
                              value: v.id,
                              child: Text(
                                  '${v.vehicleNumber} (${v.brand} ${v.model})'),
                            ))
                        .toList(),
                    onChanged: (val) =>
                        setState(() => _selectedVehicleId = val),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Service Date *',
                              style: AppTextStyles.label),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.calendar_today_rounded,
                                size: 16),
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
                          DropdownMenuItem(
                              value: 'COMPLETED', child: Text('Completed')),
                          DropdownMenuItem(
                              value: 'IN_PROGRESS', child: Text('In Progress')),
                          DropdownMenuItem(
                              value: 'SCHEDULED', child: Text('Scheduled')),
                          DropdownMenuItem(
                              value: 'CANCELLED', child: Text('Cancelled')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _status = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppDropdown<String>(
                  label: 'Maintenance Type *',
                  value: _maintenanceType,
                  items: MaintenanceRecord.commonTypes
                      .map((type) => DropdownMenuItem(
                            value: type,
                            child: Text(MaintenanceRecord.formatType(type)),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _maintenanceType = val);
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        label: 'Workshop / Vendor *',
                        hint: 'e.g. Apex Fleet Service, Bosch Car',
                        controller: _workshopController,
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Workshop is required'
                            : null,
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
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Cost required'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Work Description & Notes',
                  hint:
                      'Summary of parts replaced, mechanic notes, warranty info...',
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
                      border:
                          Border.all(color: AppColors.amber.withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: AppColors.amber, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Active repairs automatically update vehicle status to MAINTENANCE.',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.charcoal),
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
          label:
              widget.existingRecord != null ? 'Update Record' : 'Save Service',
          icon: Icons.check_circle_rounded,
          isLoading: _isSaving,
          onPressed: _handleSave,
        ),
      ],
    );
  }
}
