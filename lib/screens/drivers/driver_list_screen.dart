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

/// Screen for managing fleet drivers (CRUD, licensing, status, vehicle assignment).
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
      final list = await _driverService.getDrivers(
        search: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
        status: _selectedStatus == 'All' ? null : _selectedStatus,
      );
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
        message: 'Are you sure you want to delete driver "${driver.fullName}" (${driver.licenseNumber})? Any assigned vehicle will be unassigned.',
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
              content: Text('Failed to delete driver: ${e is ApiException ? e.message : e}'),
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            _buildHeader(isMobile),
            const SizedBox(height: 20),

            // Filter Bar
            _buildFilterBar(isMobile),
            const SizedBox(height: 16),

            // Driver Table / Content
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_errorMessage != null)
              _buildErrorBanner()
            else if (_drivers.isEmpty)
              EmptyState(
                icon: Icons.person_off_rounded,
                title: 'No Drivers Found',
                message: 'No drivers match your current search or filter criteria.',
                buttonText: 'Add New Driver',
                onButtonPressed: () => _showDriverDialog(),
              )
            else
              _buildDriverTable(isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                    '${_drivers.length} Drivers',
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
        ),
        AppButton(
          label: 'Add Driver',
          icon: Icons.person_add_rounded,
          variant: AppButtonVariant.primary,
          onPressed: () => _showDriverDialog(),
        ),
      ],
    );
  }

  Widget _buildFilterBar(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: isMobile ? double.infinity : 320,
            child: AppTextField(
              label: '',
              controller: _searchController,
              hint: 'Search by Name, License, Phone...',
              prefixIcon: Icons.search_rounded,
              onChanged: (_) => _loadDrivers(),
            ),
          ),
          SizedBox(
            width: 180,
            child: DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                labelText: 'Status Filter',
              ),
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All Statuses')),
                DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                DropdownMenuItem(value: 'ON_LEAVE', child: Text('On Leave')),
                DropdownMenuItem(value: 'SUSPENDED', child: Text('Suspended')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedStatus = val);
                  _loadDrivers();
                }
              },
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            onPressed: () {
              _searchController.clear();
              setState(() => _selectedStatus = 'All');
              _loadDrivers();
            },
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
          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: AppColors.red))),
          TextButton(onPressed: _loadDrivers, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildDriverTable(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: MaterialStateProperty.all(const Color(0xFFF8FAFC)),
            columns: const [
              DataColumn(label: Text('DRIVER NAME', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('LICENSE NUMBER', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('PHONE / CONTACT', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('EXPERIENCE', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('ASSIGNED VEHICLE', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('STATUS', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('ACTIONS', style: AppTextStyles.tableHeader)),
            ],
            rows: _drivers.map((driver) {
              return DataRow(
                cells: [
                  DataCell(
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.blueBg,
                          child: Text(
                            driver.fullName.isNotEmpty ? driver.fullName[0].toUpperCase() : 'D',
                            style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(driver.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (driver.email != null)
                              Text(driver.email!, style: const TextStyle(color: AppColors.gray500, fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        driver.licenseNumber,
                        style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  DataCell(Text(driver.phone)),
                  DataCell(Text('${driver.experienceYears ?? 0} yrs')),
                  DataCell(
                    driver.isAssigned
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.blueBg,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.directions_car_rounded, size: 14, color: AppColors.blue),
                                const SizedBox(width: 4),
                                Text(
                                  driver.assignedVehicleNumber ?? 'Assigned',
                                  style: const TextStyle(
                                    color: AppColors.blue,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const Text('Unassigned', style: TextStyle(color: AppColors.gray400, fontSize: 12)),
                  ),
                  DataCell(_buildStatusBadge(driver.status)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.blue),
                          tooltip: 'Edit Driver',
                          onPressed: () => _showDriverDialog(driver: driver),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.red),
                          tooltip: 'Delete Driver',
                          onPressed: () => _confirmDelete(driver),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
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
      case 'INACTIVE':
        bg = AppColors.redBg;
        text = AppColors.red;
        break;
      default:
        bg = AppColors.gray100;
        text = AppColors.gray600;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(color: text, fontSize: 11, fontWeight: FontWeight.w700),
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
    _experienceController = TextEditingController(text: d?.experienceYears?.toString() ?? '');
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
      email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
      status: _status,
      experienceYears: int.tryParse(_experienceController.text.trim()),
      licenseExpiryDate: _licenseExpiry,
      address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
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
          _dialogError = e is ApiException ? e.message : 'Error saving driver: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.driver != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Driver' : 'Register New Driver', style: AppTextStyles.h2),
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
                      border: Border.all(color: AppColors.red.withOpacity(0.3)),
                    ),
                    child: Text(_dialogError!, style: const TextStyle(color: AppColors.red, fontSize: 13)),
                  ),
                ],
                AppTextField(
                  label: 'Full Name *',
                  controller: _nameController,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Commercial License Number *',
                  controller: _licenseController,
                  validator: (v) => v == null || v.trim().isEmpty ? 'License number is required' : null,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: 'Phone Number *',
                        controller: _phoneController,
                        validator: (v) => v == null || v.trim().isEmpty ? 'Phone is required' : null,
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
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                          DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                          DropdownMenuItem(value: 'ON_LEAVE', child: Text('On Leave')),
                          DropdownMenuItem(value: 'SUSPENDED', child: Text('Suspended')),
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
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          child: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(isEdit ? 'Save Changes' : 'Register Driver'),
        ),
      ],
    );
  }
}
