import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/models/vehicle.dart';
import '../../data/services/api_exception.dart';
import '../../data/services/document_api_service.dart';
import '../../data/services/vehicle_api_service.dart';
import '../../models/vehicle_document.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/empty_state.dart';

/// Screen for tracking vehicle documents across the fleet with expiry alerts.
class DocumentTrackingScreen extends StatefulWidget {
  const DocumentTrackingScreen({super.key});

  @override
  State<DocumentTrackingScreen> createState() => _DocumentTrackingScreenState();
}

class _DocumentTrackingScreenState extends State<DocumentTrackingScreen> {
  final DocumentApiService _documentService = DocumentApiService();
  final VehicleApiService _vehicleService = VehicleApiService();
  final TextEditingController _searchController = TextEditingController();

  List<VehicleDocument> _documents = [];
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
      final docsFuture = _documentService.getAllDocuments();
      final vehiclesFuture = _vehicleService.getVehicles(page: 0, size: 200);

      final results = await Future.wait([docsFuture, vehiclesFuture]);
      if (mounted) {
        setState(() {
          _documents = results[0] as List<VehicleDocument>;
          _vehicles = (results[1] as dynamic).content as List<Vehicle>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is ApiException ? e.message : 'Failed to load documents: $e';
        });
      }
    }
  }

  List<VehicleDocument> get _filteredDocuments {
    final query = _searchController.text.trim().toLowerCase();
    return _documents.where((doc) {
      // Expiry filter
      if (_selectedStatusFilter == 'EXPIRED' && doc.expiryStatus != DocumentExpiryStatus.expired) {
        return false;
      }
      if (_selectedStatusFilter == 'EXPIRING_SOON' && doc.expiryStatus != DocumentExpiryStatus.expiringSoon) {
        return false;
      }
      if (_selectedStatusFilter == 'VALID' && doc.expiryStatus != DocumentExpiryStatus.valid) {
        return false;
      }

      // Type filter
      if (_selectedTypeFilter != 'ALL' && doc.documentType != _selectedTypeFilter) {
        return false;
      }

      // Search query
      if (query.isNotEmpty) {
        final matchesVehicle = doc.vehicleNumber.toLowerCase().contains(query);
        final matchesNumber = (doc.documentNumber ?? '').toLowerCase().contains(query);
        final matchesType = doc.documentType.toLowerCase().contains(query);
        final matchesNotes = (doc.notes ?? '').toLowerCase().contains(query);
        return matchesVehicle || matchesNumber || matchesType || matchesNotes;
      }

      return true;
    }).toList();
  }

  void _showUploadDialog({String? preselectedVehicleId}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DocumentUploadDialog(
        vehicles: _vehicles,
        preselectedVehicleId: preselectedVehicleId,
        onUploaded: () {
          _loadData();
        },
      ),
    );
  }

  Future<void> _confirmDelete(VehicleDocument doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: 'Delete Document',
        message: 'Are you sure you want to delete ${doc.documentType.replaceAll('_', ' ')} (${doc.documentNumber ?? 'No number'}) for vehicle ${doc.vehicleNumber}?',
        confirmLabel: 'Delete Document',
        isDestructive: true,
      ),
    );

    if (confirmed == true) {
      try {
        await _documentService.deleteDocument(doc.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Document deleted successfully.'),
              backgroundColor: AppColors.green,
            ),
          );
          _loadData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete document: ${e is ApiException ? e.message : e}'),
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
    final filtered = _filteredDocuments;

    final expiredCount = _documents.where((d) => d.expiryStatus == DocumentExpiryStatus.expired).length;
    final expiringSoonCount = _documents.where((d) => d.expiryStatus == DocumentExpiryStatus.expiringSoon).length;
    final validCount = _documents.where((d) => d.expiryStatus == DocumentExpiryStatus.valid).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isMobile),
            const SizedBox(height: 20),
            _buildStatCards(expiredCount, expiringSoonCount, validCount),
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
                title: 'No Documents Found',
                description: _documents.isEmpty
                    ? 'No vehicle documents registered yet. Upload registrations, tax tokens, and insurance to begin tracking expiry.'
                    : 'No documents match the active filter or search criteria.',
                buttonText: _documents.isEmpty ? 'Upload Document' : 'Clear Filters',
                onActionPressed: _documents.isEmpty ? _showUploadDialog : () {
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
          const Text('Vehicle Documents & Expiry', style: AppTextStyles.h1),
          const SizedBox(height: 4),
          const Text(
            'Track registration, tax tokens, insurance, fitness certificates and compliance.',
            style: AppTextStyles.subtitle,
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Upload Document',
            icon: Icons.upload_file_rounded,
            variant: AppButtonVariant.primary,
            fullWidth: true,
            onPressed: _showUploadDialog,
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
            Text('Vehicle Documents & Expiry', style: AppTextStyles.h1),
            SizedBox(height: 4),
            Text(
              'Track registration, tax tokens, insurance, fitness certificates and compliance.',
              style: AppTextStyles.subtitle,
            ),
          ],
        ),
        AppButton(
          label: 'Upload Document',
          icon: Icons.upload_file_rounded,
          variant: AppButtonVariant.primary,
          onPressed: _showUploadDialog,
        ),
      ],
    );
  }

  Widget _buildStatCards(int expired, int expiringSoon, int valid) {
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
              title: 'Total Documents',
              count: _documents.length,
              color: AppColors.primary,
              icon: Icons.description_rounded,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'Expired Documents',
              count: expired,
              color: AppColors.red,
              icon: Icons.warning_amber_rounded,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'Expiring Soon (30d)',
              count: expiringSoon,
              color: AppColors.amber,
              icon: Icons.timer_outlined,
              width: cardWidth,
            ),
            _buildMetricCard(
              title: 'Compliant & Valid',
              count: valid,
              color: AppColors.green,
              icon: Icons.check_circle_outline_rounded,
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required int count,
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
                  count.toString(),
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
              hint: 'Search vehicle, document #, type...',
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
                DropdownMenuItem(value: 'ALL', child: Text('All Expiry States')),
                DropdownMenuItem(value: 'EXPIRED', child: Text('Expired Only')),
                DropdownMenuItem(value: 'EXPIRING_SOON', child: Text('Expiring Soon')),
                DropdownMenuItem(value: 'VALID', child: Text('Valid Only')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedStatusFilter = val);
              },
            ),
          ),
          SizedBox(
            width: isMobile ? double.infinity : 200,
            child: AppDropdown<String>(
              label: '',
              value: _selectedTypeFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All Document Types')),
                DropdownMenuItem(value: 'REGISTRATION', child: Text('Registration')),
                DropdownMenuItem(value: 'TAX_TOKEN', child: Text('Tax Token')),
                DropdownMenuItem(value: 'INSURANCE', child: Text('Insurance')),
                DropdownMenuItem(value: 'FITNESS_CERTIFICATE', child: Text('Fitness Certificate')),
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

  Widget _buildTableCard(List<VehicleDocument> docs, bool isMobile) {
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
              DataColumn(label: Text('Document Type', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Document #', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Issue Date', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Expiry Date', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Status & Validity', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('File', style: AppTextStyles.tableHeader)),
              DataColumn(label: Text('Actions', style: AppTextStyles.tableHeader)),
            ],
            rows: docs.map((doc) => _buildDataRow(doc)).toList(),
          ),
        ),
      ),
    );
  }

  DataRow _buildDataRow(VehicleDocument doc) {
    return DataRow(
      cells: [
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_car_filled_outlined, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                doc.vehicleNumber,
                style: AppTextStyles.bodyText.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        DataCell(
          Text(_formatDocType(doc.documentType), style: AppTextStyles.bodyText),
        ),
        DataCell(
          Text(doc.documentNumber ?? '—', style: AppTextStyles.caption),
        ),
        DataCell(
          Text(
            doc.issueDate != null
                ? '${doc.issueDate!.year}-${doc.issueDate!.month.toString().padLeft(2, '0')}-${doc.issueDate!.day.toString().padLeft(2, '0')}'
                : '—',
            style: AppTextStyles.caption,
          ),
        ),
        DataCell(
          Text(
            doc.expiryDate != null
                ? '${doc.expiryDate!.year}-${doc.expiryDate!.month.toString().padLeft(2, '0')}-${doc.expiryDate!.day.toString().padLeft(2, '0')}'
                : 'No Expiry',
            style: AppTextStyles.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: doc.expiryStatus == DocumentExpiryStatus.expired
                  ? AppColors.red
                  : (doc.expiryStatus == DocumentExpiryStatus.expiringSoon
                      ? AppColors.amber
                      : AppColors.charcoal),
            ),
          ),
        ),
        DataCell(_buildExpiryBadge(doc)),
        DataCell(
          doc.fileName != null
              ? Tooltip(
                  message: doc.fileName!,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.attach_file_rounded, size: 16, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        doc.fileName!.length > 14
                            ? '${doc.fileName!.substring(0, 12)}...'
                            : doc.fileName!,
                        style: AppTextStyles.caption.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                )
              : const Text('None', style: AppTextStyles.caption),
        ),
        DataCell(
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red, size: 20),
            tooltip: 'Delete Document',
            onPressed: () => _confirmDelete(doc),
          ),
        ),
      ],
    );
  }

  Widget _buildExpiryBadge(VehicleDocument doc) {
    Color bg;
    Color text;
    String label;

    switch (doc.expiryStatus) {
      case DocumentExpiryStatus.expired:
        bg = AppColors.redBg;
        text = AppColors.red;
        final days = doc.daysUntilExpiry != null ? (-doc.daysUntilExpiry!).toString() : '';
        label = days.isNotEmpty ? 'Expired ($days d ago)' : 'Expired';
        break;
      case DocumentExpiryStatus.expiringSoon:
        bg = AppColors.amberBg;
        text = AppColors.amber;
        final days = doc.daysUntilExpiry?.toString() ?? '30';
        label = 'Expires in $days d';
        break;
      case DocumentExpiryStatus.valid:
        bg = AppColors.greenBg;
        text = AppColors.green;
        final days = doc.daysUntilExpiry?.toString() ?? '';
        label = days.isNotEmpty ? 'Valid ($days d)' : 'Valid';
        break;
      default:
        bg = AppColors.gray100;
        text = AppColors.gray600;
        label = 'No Expiry';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: text, fontWeight: FontWeight.bold, fontSize: 12),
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
          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: AppColors.red))),
          TextButton(onPressed: _loadData, child: const Text('Retry')),
        ],
      ),
    );
  }

  String _formatDocType(String type) {
    switch (type) {
      case 'REGISTRATION':
        return 'Registration';
      case 'TAX_TOKEN':
        return 'Tax Token';
      case 'INSURANCE':
        return 'Insurance Policy';
      case 'FITNESS_CERTIFICATE':
        return 'Fitness Certificate';
      default:
        return 'Other Document';
    }
  }
}

/// Dialog for uploading or recording a new vehicle document.
class _DocumentUploadDialog extends StatefulWidget {
  final List<Vehicle> vehicles;
  final String? preselectedVehicleId;
  final VoidCallback onUploaded;

  const _DocumentUploadDialog({
    required this.vehicles,
    this.preselectedVehicleId,
    required this.onUploaded,
  });

  @override
  State<_DocumentUploadDialog> createState() => _DocumentUploadDialogState();
}

class _DocumentUploadDialogState extends State<_DocumentUploadDialog> {
  final _formKey = GlobalKey<FormState>();
  final DocumentApiService _documentService = DocumentApiService();

  String? _selectedVehicleId;
  String _documentType = 'REGISTRATION';
  final TextEditingController _docNumberController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _fileNameController = TextEditingController();

  DateTime? _issueDate;
  DateTime? _expiryDate;
  bool _isSaving = false;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedVehicleId != null) {
      _selectedVehicleId = widget.preselectedVehicleId;
    } else if (widget.vehicles.isNotEmpty) {
      _selectedVehicleId = widget.vehicles.first.id;
    }
    _fileNameController.text = 'Registration_Doc_${DateTime.now().millisecondsSinceEpoch}.pdf';
  }

  @override
  void dispose() {
    _docNumberController.dispose();
    _notesController.dispose();
    _fileNameController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isExpiry}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isExpiry ? (_expiryDate ?? now.add(const Duration(days: 365))) : (_issueDate ?? now),
      firstDate: DateTime(2000),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() {
        if (isExpiry) {
          _expiryDate = picked;
        } else {
          _issueDate = picked;
        }
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null || _selectedVehicleId!.isEmpty) {
      setState(() => _dialogError = 'Please select a vehicle');
      return;
    }

    setState(() {
      _isSaving = true;
      _dialogError = null;
    });

    try {
      final doc = VehicleDocument(
        id: '',
        vehicleId: _selectedVehicleId!,
        vehicleNumber: '',
        documentType: _documentType,
        documentNumber: _docNumberController.text.trim().isEmpty ? null : _docNumberController.text.trim(),
        issueDate: _issueDate,
        expiryDate: _expiryDate,
        fileName: _fileNameController.text.trim().isEmpty ? null : _fileNameController.text.trim(),
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        expiryStatus: DocumentExpiryStatus.valid,
      );

      await _documentService.createDocument(_selectedVehicleId!, doc);

      if (mounted) {
        Navigator.of(context).pop();
        widget.onUploaded();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _dialogError = e is ApiException ? e.message : 'Upload failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius)),
      title: const Row(
        children: [
          Icon(Icons.upload_file_rounded, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Upload Vehicle Document', style: AppTextStyles.h2),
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
                if (widget.preselectedVehicleId == null) ...[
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

                // Document Type
                AppDropdown<String>(
                  label: 'Document Type *',
                  value: _documentType,
                  items: const [
                    DropdownMenuItem(value: 'REGISTRATION', child: Text('Vehicle Registration')),
                    DropdownMenuItem(value: 'TAX_TOKEN', child: Text('Tax Token')),
                    DropdownMenuItem(value: 'INSURANCE', child: Text('Insurance Policy')),
                    DropdownMenuItem(value: 'FITNESS_CERTIFICATE', child: Text('Fitness Certificate')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Other Certificate / Document')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _documentType = val;
                        _fileNameController.text = '${val.toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}.pdf';
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Document Number
                AppTextField(
                  label: 'Document / Policy Number',
                  hint: 'e.g. REG-884920, INS-99210-X',
                  controller: _docNumberController,
                ),
                const SizedBox(height: 16),

                // Date pickers row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Issue Date', style: AppTextStyles.label),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.calendar_today_rounded, size: 16),
                            label: Text(
                              _issueDate != null
                                  ? '${_issueDate!.year}-${_issueDate!.month.toString().padLeft(2, '0')}-${_issueDate!.day.toString().padLeft(2, '0')}'
                                  : 'Select Issue Date',
                              style: AppTextStyles.bodyText,
                            ),
                            onPressed: () => _pickDate(isExpiry: false),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Expiry Date *', style: AppTextStyles.label),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.event_busy_rounded, size: 16, color: AppColors.primary),
                            label: Text(
                              _expiryDate != null
                                  ? '${_expiryDate!.year}-${_expiryDate!.month.toString().padLeft(2, '0')}-${_expiryDate!.day.toString().padLeft(2, '0')}'
                                  : 'Select Expiry Date',
                              style: AppTextStyles.bodyText.copyWith(
                                color: _expiryDate == null ? AppColors.red : AppColors.charcoal,
                              ),
                            ),
                            onPressed: () => _pickDate(isExpiry: true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Simulated File Attachment
                AppTextField(
                  label: 'Document File Attachment',
                  hint: 'file_document.pdf',
                  controller: _fileNameController,
                  suffixIcon: const Icon(Icons.attach_file_rounded),
                ),
                const SizedBox(height: 16),

                // Notes
                AppTextField(
                  label: 'Notes / Remarks',
                  hint: 'Optional issuer details, terms, coverage limit...',
                  controller: _notesController,
                  maxLines: 2,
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
          label: 'Upload Document',
          icon: Icons.check_circle_rounded,
          isLoading: _isSaving,
          onPressed: _handleSave,
        ),
      ],
    );
  }
}
