import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/services/api_exception.dart';
import '../../data/services/driver_api_service.dart';
import '../../models/driver.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/table_pagination_footer.dart';

/// Screen for managing fleet drivers (CRUD, licensing, status, vehicle assignment).
/// Supports filtered search, status filtering, and pagination matching Vehicle List UI.
class DriverListScreen extends StatefulWidget {
  const DriverListScreen({super.key});

  @override
  State<DriverListScreen> createState() => _DriverListScreenState();
}

class _DriverListScreenState extends State<DriverListScreen> {
  final DriverApiService _driverService = DriverApiService();
  final TextEditingController _searchController = TextEditingController();

  List<Driver> _drivers = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedStatus = 'All';

  int _currentPage = 0;
  int _rowsPerPage = 8;

  @override
  void initState() {
    super.initState();
    _loadDrivers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDrivers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await _driverService.getDrivers(size: 200);
      if (mounted) {
        setState(() {
          _drivers = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is ApiException ? e.message : 'Failed to load drivers: $e';
        });
      }
    }
  }

  List<Driver> get _filteredDrivers {
    final query = _searchController.text.trim().toLowerCase();
    return _drivers.where((driver) {
      if (_selectedStatus != 'All' &&
          driver.status.toUpperCase() != _selectedStatus.toUpperCase()) {
        return false;
      }

      if (query.isNotEmpty) {
        final matchesName = driver.fullName.toLowerCase().contains(query);
        final matchesLicense = driver.licenseNumber.toLowerCase().contains(query);
        final matchesPhone = driver.phone.toLowerCase().contains(query);
        final matchesEmail = (driver.email ?? '').toLowerCase().contains(query);
        final matchesVehicle =
            (driver.assignedVehicleNumber ?? '').toLowerCase().contains(query);
        return matchesName ||
            matchesLicense ||
            matchesPhone ||
            matchesEmail ||
            matchesVehicle;
      }

      return true;
    }).toList();
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedStatus = 'All';
      _currentPage = 0;
    });
  }

  void _showDriverDialog({Driver? driver}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DriverFormDialog(
        driver: driver,
        onSaved: () {
          _loadDrivers();
        },
      ),
    );
  }

  Future<void> _confirmDelete(Driver driver) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: 'Delete Driver',
        message:
            'Are you sure you want to delete driver "${driver.fullName}" (${driver.licenseNumber})? Any assigned vehicle will be unassigned.',
        confirmLabel: 'Delete Driver',
        isDestructive: true,
      ),
    );

    if (confirmed == true) {
      try {
        await _driverService.deleteDriver(driver.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Driver ${driver.fullName} deleted successfully.'),
              backgroundColor: AppColors.green,
            ),
          );
          _loadDrivers();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Failed to delete driver: ${e is ApiException ? e.message : e}'),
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
    final filtered = _filteredDrivers;
    final hasActiveFilters =
        _searchController.text.trim().isNotEmpty || _selectedStatus != 'All';

    final totalFiltered = filtered.length;
    final totalPages = (totalFiltered / _rowsPerPage).ceil();
    final safeTotalPages = totalPages > 0 ? totalPages : 1;
    final safeCurrentPage = _currentPage.clamp(0, safeTotalPages - 1);

    final startIndex = safeCurrentPage * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage).clamp(0, totalFiltered);
    final pagedList = startIndex < totalFiltered
        ? filtered.sublist(startIndex, endIndex)
        : <Driver>[];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isMobile, totalFiltered, hasActiveFilters),
            const SizedBox(height: 20),
            _buildFilterBar(isMobile, hasActiveFilters),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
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
    required List<Driver> pagedList,
    required int totalFiltered,
    required int safeCurrentPage,
    required int safeTotalPages,
    required int startIndex,
    required int endIndex,
    required bool hasActiveFilters,
    required bool isMobile,
  }) {
    if (_isLoading && _drivers.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(color: AppColors.corporateBlue),
        ),
      );
    }

    if (_errorMessage != null && _drivers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: _buildErrorBanner(),
      );
    }

    if (totalFiltered == 0) {
      return EmptyState(
        icon: Icons.person_off_rounded,
        title: hasActiveFilters ? 'No Matching Drivers' : 'No Drivers Found',
        message: hasActiveFilters
            ? 'No drivers matched your current search or filter criteria.'
            : 'No drivers have been registered yet.',
        buttonText: hasActiveFilters ? 'Reset Filters' : 'Add New Driver',
        onButtonPressed:
            hasActiveFilters ? _clearFilters : () => _showDriverDialog(),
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
        _buildDriverTable(pagedList),
        const Divider(color: AppColors.border, height: 1),
        TablePaginationFooter(
          totalElements: totalFiltered,
          currentPage: safeCurrentPage,
          totalPages: safeTotalPages,
          startIndex: startIndex,
          endIndex: endIndex,
          rowsPerPage: _rowsPerPage,
          itemLabel: 'drivers',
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

  Widget _buildHeader(bool isMobile, int totalFiltered, bool hasActiveFilters) {
    final badgeText = hasActiveFilters
        ? '$totalFiltered of ${_drivers.length} Drivers'
        : '${_drivers.length} Drivers';

    final titleSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Driver Management', style: AppTextStyles.h1),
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
          'Manage authorized personnel, commercial licenses, contact details, and vehicle assignments.',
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
            label: 'Add Driver',
            icon: Icons.person_add_rounded,
            variant: AppButtonVariant.primary,
            fullWidth: true,
            onPressed: () => _showDriverDialog(),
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
          label: 'Add Driver',
          icon: Icons.person_add_rounded,
          variant: AppButtonVariant.primary,
          onPressed: () => _showDriverDialog(),
        ),
      ],
    );
  }

  Widget _buildFilterBar(bool isMobile, bool hasActiveFilters) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: isMobile ? double.infinity : 320,
            child: AppTextField(
              label: '',
              controller: _searchController,
              hint: 'Search by Name, License, Phone, Vehicle...',
              prefixIcon: Icons.search_rounded,
              onChanged: (_) => setState(() => _currentPage = 0),
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 190,
            child: DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: InputDecoration(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                labelText: 'Status Filter',
              ),
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All Statuses')),
                DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                DropdownMenuItem(value: 'ON_LEAVE', child: Text('On Leave')),
                DropdownMenuItem(value: 'SUSPENDED', child: Text('Suspended')),
                DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedStatus = val;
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
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onPressed: _loadDrivers,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.redBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.red.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.red),
          const SizedBox(width: 12),
          Expanded(
              child: Text(_errorMessage!,
                  style: const TextStyle(color: AppColors.red))),
          TextButton(onPressed: _loadDrivers, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildDriverTable(List<Driver> drivers) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth:
                  constraints.maxWidth < 880 ? 880 : constraints.maxWidth,
            ),
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(AppColors.tableHeaderBg),
              dataRowColor: MaterialStateProperty.resolveWith((states) {
                if (states.contains(MaterialState.hovered)) {
                  return AppColors.tableHeaderBg;
                }
                return AppColors.white;
              }),
              headingRowHeight: 48,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 62,
              horizontalMargin: 16,
              columnSpacing: 18,
              dividerThickness: 1,
              columns: const [
                DataColumn(
                  label: Text('DRIVER NAME',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('LICENSE NUMBER',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('PHONE / CONTACT',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('EXPERIENCE',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('ASSIGNED VEHICLE',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('STATUS',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
                DataColumn(
                  label: Text('ACTIONS',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                          letterSpacing: 0.5)),
                ),
              ],
              rows: drivers.map((driver) {
                return DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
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
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(driver.fullName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              if (driver.email != null)
                                Text(driver.email!,
                                    style: const TextStyle(
                                        color: AppColors.gray500, fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          driver.licenseNumber,
                          style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              fontSize: 12),
                        ),
                      ),
                    ),
                    DataCell(Text(driver.phone, style: AppTextStyles.tableCell)),
                    DataCell(Text('${driver.experienceYears ?? 0} yrs',
                        style: AppTextStyles.tableCell)),
                    DataCell(
                      driver.isAssigned
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.plateBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.plateBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.directions_car_rounded,
                                      size: 14, color: AppColors.deepBlue),
                                  const SizedBox(width: 5),
                                  Text(
                                    driver.assignedVehicleNumber ?? 'Assigned',
                                    style: const TextStyle(
                                      color: AppColors.deepBlue,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const Text('Unassigned',
                              style: TextStyle(
                                  color: AppColors.gray400, fontSize: 12)),
                    ),
                    DataCell(_buildStatusBadge(driver.status)),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildActionButton(
                            icon: Icons.edit_outlined,
                            tooltip: 'Edit Driver',
                            color: AppColors.corporateBlue,
                            bgColor: AppColors.actionEditBg,
                            borderColor: AppColors.actionEditBorder,
                            onTap: () => _showDriverDialog(driver: driver),
                          ),
                          const SizedBox(width: 6),
                          _buildActionButton(
                            icon: Icons.delete_outline_rounded,
                            tooltip: 'Delete Driver',
                            color: AppColors.red,
                            bgColor: AppColors.actionDeleteBg,
                            borderColor: AppColors.actionDeleteBorder,
                            onTap: () => _confirmDelete(driver),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        );
      },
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

  Widget _buildStatusBadge(String status) {
    Color bg;
    Color text;
    String displayLabel;
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        bg = AppColors.greenBg;
        text = AppColors.green;
        displayLabel = 'Active';
        break;
      case 'ON_LEAVE':
        bg = AppColors.amberBg;
        text = AppColors.amber;
        displayLabel = 'On Leave';
        break;
      case 'SUSPENDED':
        bg = AppColors.redBg;
        text = AppColors.red;
        displayLabel = 'Suspended';
        break;
      case 'INACTIVE':
        bg = AppColors.gray100;
        text = AppColors.gray600;
        displayLabel = 'Inactive';
        break;
      default:
        bg = AppColors.gray100;
        text = AppColors.gray600;
        displayLabel = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        displayLabel,
        style:
            TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Modal Dialog for adding or updating driver records with full validation.
class _DriverFormDialog extends StatefulWidget {
  final Driver? driver;
  final VoidCallback onSaved;

  const _DriverFormDialog({this.driver, required this.onSaved});

  @override
  State<_DriverFormDialog> createState() => _DriverFormDialogState();
}

class _DriverFormDialogState extends State<_DriverFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final DriverApiService _driverService = DriverApiService();

  late TextEditingController _nameController;
  late TextEditingController _licenseController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _experienceController;
  late TextEditingController _addressController;
  String _status = 'ACTIVE';
  DateTime? _licenseExpiry;
  bool _isSaving = false;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    final d = widget.driver;
    _nameController = TextEditingController(text: d?.fullName ?? '');
    _licenseController = TextEditingController(text: d?.licenseNumber ?? '');
    _phoneController = TextEditingController(text: d?.phone ?? '');
    _emailController = TextEditingController(text: d?.email ?? '');
    _experienceController =
        TextEditingController(text: d?.experienceYears?.toString() ?? '');
    _addressController = TextEditingController(text: d?.address ?? '');
    _status = d?.status ?? 'ACTIVE';
    _licenseExpiry = d?.licenseExpiryDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _licenseController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _experienceController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _dialogError = null;
    });

    final driver = Driver(
      id: widget.driver?.id ?? '',
      fullName: _nameController.text.trim(),
      licenseNumber: _licenseController.text.trim(),
      phone: _phoneController.text.trim(),
      email: _emailController.text.trim().isEmpty
          ? null
          : _emailController.text.trim(),
      status: _status,
      experienceYears: int.tryParse(_experienceController.text.trim()),
      licenseExpiryDate: _licenseExpiry,
      address: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
    );

    try {
      if (widget.driver != null) {
        await _driverService.updateDriver(widget.driver!.id, driver);
      } else {
        await _driverService.createDriver(driver);
      }
      if (mounted) {
        Navigator.of(context).pop();
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _dialogError =
              e is ApiException ? e.message : 'Error saving driver: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.driver != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Driver' : 'Register New Driver',
          style: AppTextStyles.h2),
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
                      border:
                          Border.all(color: AppColors.red.withOpacity(0.3)),
                    ),
                    child: Text(_dialogError!,
                        style:
                            const TextStyle(color: AppColors.red, fontSize: 13)),
                  ),
                ],
                AppTextField(
                  label: 'Full Name *',
                  controller: _nameController,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Full name is required'
                      : null,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Commercial License Number *',
                  controller: _licenseController,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'License number is required'
                      : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Phone Number *',
                        controller: _phoneController,
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Phone is required'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: AppTextField(
                        label: 'Email Address',
                        controller: _emailController,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Experience (Years)',
                        controller: _experienceController,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _status,
                        decoration: const InputDecoration(
                          labelText: 'Employment Status',
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                          DropdownMenuItem(
                              value: 'ON_LEAVE', child: Text('On Leave')),
                          DropdownMenuItem(
                              value: 'SUSPENDED', child: Text('Suspended')),
                          DropdownMenuItem(
                              value: 'INACTIVE', child: Text('Inactive')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Address / Terminal Depot',
                  controller: _addressController,
                ),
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
          label: isEdit ? 'Save Changes' : 'Register Driver',
          icon: Icons.check_circle_rounded,
          isLoading: _isSaving,
          onPressed: _submit,
        ),
      ],
    );
  }
}
