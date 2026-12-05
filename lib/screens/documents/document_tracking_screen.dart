import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/web_file_picker.dart';
import '../../data/models/vehicle.dart';
import '../../data/services/api_exception.dart';
import '../../data/services/document_api_service.dart';
import '../../data/services/vehicle_api_service.dart';
import '../../models/vehicle_document.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/document_view_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/filter_toolbar_widgets.dart';
import '../../widgets/select_vehicle_dialog.dart';
import '../../widgets/table_pagination_footer.dart';

/// Screen for tracking vehicle documents across the fleet with expiry alerts.
/// Supports search, expiry/type filtering, and pagination matching Vehicle List UI.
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
      final docsFuture = _documentService.getAllDocuments();
      final vehiclesFuture = _vehicleService.getVehicles(page: 0, size: 100);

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
          _errorMessage = e is ApiException
              ? e.message
              : 'Failed to load documents: $e';
        });
      }
    }
  }

  List<VehicleDocument> get _filteredDocuments {
    final query = _searchController.text.trim().toLowerCase();
    return _documents.where((doc) {
      if (_selectedStatusFilter == 'EXPIRED' &&
          doc.expiryStatus != DocumentExpiryStatus.expired) {
        return false;
      }
      if (_selectedStatusFilter == 'EXPIRING_SOON' &&
          doc.expiryStatus != DocumentExpiryStatus.expiringSoon) {
        return false;
      }
      if (_selectedStatusFilter == 'VALID' &&
          doc.expiryStatus != DocumentExpiryStatus.valid) {
        return false;
      }
      if (_selectedStatusFilter == 'NO_EXPIRY' &&
          doc.expiryStatus != DocumentExpiryStatus.noExpiry) {
        return false;
      }

      if (_selectedTypeFilter != 'ALL') {
        if (_selectedTypeFilter == 'OTHER') {
          const standardTypes = {
            'REGISTRATION',
            'TAX_TOKEN',
            'INSURANCE',
            'FITNESS_CERTIFICATE',
          };
          if (standardTypes.contains(doc.documentType.toUpperCase())) {
            return false;
          }
        } else if (doc.documentType != _selectedTypeFilter) {
          return false;
        }
      }

      if (query.isNotEmpty) {
        final matchesVehicle = doc.vehicleNumber.toLowerCase().contains(query);
        final matchesNumber =
            (doc.documentNumber ?? '').toLowerCase().contains(query);
        final matchesType = doc.documentType.toLowerCase().contains(query);
        final matchesFormattedType =
            _formatDocType(doc.documentType).toLowerCase().contains(query);
        final matchesNotes = (doc.notes ?? '').toLowerCase().contains(query);
        return matchesVehicle ||
            matchesNumber ||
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
        message:
            'Are you sure you want to delete ${doc.documentType.replaceAll('_', ' ')} (${doc.documentNumber ?? 'No number'}) for vehicle ${doc.vehicleNumber}?',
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
              content: Text(
                  'Failed to delete document: ${e is ApiException ? e.message : e}'),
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
        : <VehicleDocument>[];

    final expiredCount = _documents
        .where((d) => d.expiryStatus == DocumentExpiryStatus.expired)
        .length;
    final expiringSoonCount = _documents
        .where((d) => d.expiryStatus == DocumentExpiryStatus.expiringSoon)
        .length;
    final validCount = _documents
        .where((d) => d.expiryStatus == DocumentExpiryStatus.valid)
        .length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.contentPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isMobile, totalFiltered, hasActiveFilters),
            const SizedBox(height: 20),
            _buildStatCards(expiredCount, expiringSoonCount, validCount),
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
    required List<VehicleDocument> pagedList,
    required int totalFiltered,
    required int safeCurrentPage,
    required int safeTotalPages,
    required int startIndex,
    required int endIndex,
    required bool hasActiveFilters,
    required bool isMobile,
  }) {
    if (_isLoading && _documents.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(color: AppColors.corporateBlue),
        ),
      );
    }

    if (_errorMessage != null && _documents.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: _buildErrorBanner(),
      );
    }

    if (totalFiltered == 0) {
      return EmptyState(
        icon: Icons.description_outlined,
        title: 'No Documents Found',
        description: _documents.isEmpty
            ? 'No vehicle documents registered yet. Upload registrations, tax tokens, and insurance to begin tracking expiry.'
            : 'No documents match the active filter or search criteria.',
        buttonText: _documents.isEmpty ? 'Upload Document' : 'Clear Filters',
        onActionPressed:
            _documents.isEmpty ? _showUploadDialog : _clearFilters,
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
          itemLabel: 'documents',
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
        ? '$totalFiltered of ${_documents.length} Documents'
        : '${_documents.length} Documents';

    final titleSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Vehicle Documents & Expiry', style: AppTextStyles.h1),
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
          'Track registration, tax tokens, insurance, fitness certificates and compliance.',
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
        Expanded(child: titleSection),
        const SizedBox(width: 16),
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
    return FilterToolbarCard(
      children: [
        FilterSearchField(
          controller: _searchController,
          hintText: 'Search vehicle, document #, type...',
          isMobile: isMobile,
          desktopWidth: 280,
          onChanged: (_) => setState(() => _currentPage = 0),
          onClear: () {
            _searchController.clear();
            setState(() => _currentPage = 0);
          },
        ),
        FilterDropdownBox<String>(
          value: _selectedStatusFilter,
          icon: Icons.filter_list_rounded,
          isMobile: isMobile,
          items: const [
            DropdownMenuItem(value: 'ALL', child: Text('All Expiry States')),
            DropdownMenuItem(value: 'EXPIRED', child: Text('Expired Only')),
            DropdownMenuItem(
                value: 'EXPIRING_SOON', child: Text('Expiring Soon')),
            DropdownMenuItem(value: 'VALID', child: Text('Valid Only')),
            DropdownMenuItem(value: 'NO_EXPIRY', child: Text('No Expiry')),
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
        FilterDropdownBox<String>(
          value: _selectedTypeFilter,
          icon: Icons.description_outlined,
          isMobile: isMobile,
          items: const [
            DropdownMenuItem(value: 'ALL', child: Text('All Document Types')),
            DropdownMenuItem(
                value: 'REGISTRATION', child: Text('Registration')),
            DropdownMenuItem(value: 'TAX_TOKEN', child: Text('Tax Token')),
            DropdownMenuItem(value: 'INSURANCE', child: Text('Insurance')),
            DropdownMenuItem(
                value: 'FITNESS_CERTIFICATE',
                child: Text('Fitness Certificate')),
            DropdownMenuItem(value: 'OTHER', child: Text('Other')),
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
        FilterRefreshButton(onPressed: _loadData),
        if (hasActiveFilters) FilterResetButton(onPressed: _clearFilters),
      ],
    );
  }

  Widget _buildTableContent(List<VehicleDocument> docs) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth:
                  constraints.maxWidth < 940 ? 940 : constraints.maxWidth,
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
                    label: Text('DOCUMENT TYPE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('DOCUMENT #',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('ISSUE DATE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('EXPIRY DATE',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('STATUS & VALIDITY',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5))),
                DataColumn(
                    label: Text('FILE',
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
              rows: docs.map((doc) => _buildDataRow(doc)).toList(),
            ),
          ),
        );
      },
    );
  }

  DataRow _buildDataRow(VehicleDocument doc) {
    return DataRow(
      cells: [
        DataCell(_buildVehicleNumberBadge(doc.vehicleNumber)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              _formatDocType(doc.documentType),
              style: const TextStyle(
                color: AppColors.charcoal,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        DataCell(
          Text(doc.documentNumber ?? '—',
              style: AppTextStyles.tableCell.copyWith(fontFamily: 'monospace')),
        ),
        DataCell(
          Text(
            doc.issueDate != null
                ? '${doc.issueDate!.year}-${doc.issueDate!.month.toString().padLeft(2, '0')}-${doc.issueDate!.day.toString().padLeft(2, '0')}'
                : '—',
            style: AppTextStyles.tableCell,
          ),
        ),
        DataCell(
          Text(
            doc.expiryDate != null
                ? '${doc.expiryDate!.year}-${doc.expiryDate!.month.toString().padLeft(2, '0')}-${doc.expiryDate!.day.toString().padLeft(2, '0')}'
                : 'No Expiry',
            style: AppTextStyles.tableCell.copyWith(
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
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: 'View ${doc.fileName!}',
                      child: InkWell(
                        onTap: () =>
                            DocumentViewDialog.show(context, document: doc),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.attach_file_rounded,
                                  size: 16, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                doc.fileName!.length > 16
                                    ? '${doc.fileName!.substring(0, 14)}...'
                                    : doc.fileName!,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.deepBlue,
                                  fontSize: 12,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (doc.filePath != null && doc.filePath!.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.download_rounded,
                            size: 16, color: AppColors.corporateBlue),
                        tooltip: 'Download Uploaded File',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _downloadDocumentFile(doc),
                      ),
                    ],
                  ],
                )
              : const Text('None', style: AppTextStyles.caption),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DocumentViewActionButton(document: doc),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Delete Document',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _confirmDelete(doc),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.actionDeleteBg,
                        borderRadius: BorderRadius.circular(6),
                        border:
                            Border.all(color: AppColors.actionDeleteBorder),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.red, size: 16),
                    ),
                  ),
                ),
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

  Widget _buildExpiryBadge(VehicleDocument doc) {
    Color bg;
    Color text;
    String label;

    switch (doc.expiryStatus) {
      case DocumentExpiryStatus.expired:
        bg = AppColors.redBg;
        text = AppColors.red;
        final days =
            doc.daysUntilExpiry != null ? (-doc.daysUntilExpiry!).toString() : '';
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
        style:
            TextStyle(color: text, fontWeight: FontWeight.bold, fontSize: 12),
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

  Future<void> _downloadDocumentFile(VehicleDocument doc) async {
    try {
      final bytes = await _documentService.downloadFileBytes(doc.id);
      downloadDocumentBytes(
        bytes,
        doc.fileName ?? 'document_${doc.id}',
        mimeType: doc.fileType,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Download failed: ${e is ApiException ? e.message : e}'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    }
  }

  String _formatDocType(String type) {
    switch (type.toUpperCase()) {
      case 'REGISTRATION':
        return 'Registration';
      case 'TAX_TOKEN':
        return 'Tax Token';
      case 'INSURANCE':
        return 'Insurance Policy';
      case 'FITNESS_CERTIFICATE':
        return 'Fitness Certificate';
      case 'OTHER':
        return 'Other Document';
      default:
        return type
            .replaceAll('_', ' ')
            .split(' ')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
            .join(' ');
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
  final TextEditingController _customTypeController = TextEditingController();
  final TextEditingController _docNumberController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  PickedDocumentFile? _pickedFile;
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
  }

  @override
  void dispose() {
    _customTypeController.dispose();
    _docNumberController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _browseFile() async {
    final file = await pickDocumentFile();
    if (file != null && mounted) {
      setState(() => _pickedFile = file);
    }
  }

  Future<void> _pickDate({required bool isExpiry}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isExpiry
          ? (_expiryDate ?? now.add(const Duration(days: 365)))
          : (_issueDate ?? now),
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

    final resolvedDocType = _documentType == 'OTHER'
        ? _customTypeController.text
            .trim()
            .toUpperCase()
            .replaceAll(RegExp(r'\s+'), '_')
        : _documentType;

    if (resolvedDocType.isEmpty) {
      setState(() => _dialogError = 'Please specify the custom document type');
      return;
    }

    setState(() {
      _isSaving = true;
      _dialogError = null;
    });

    try {
      await _documentService.uploadDocument(
        vehicleId: _selectedVehicleId!,
        documentType: resolvedDocType,
        documentNumber: _docNumberController.text.trim().isEmpty
            ? null
            : _docNumberController.text.trim(),
        issueDate: _issueDate,
        expiryDate: _expiryDate,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        fileBytes: _pickedFile?.bytes,
        fileName: _pickedFile?.name,
      );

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
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius)),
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
                    child: Text(_dialogError!,
                        style: const TextStyle(color: AppColors.red)),
                  ),
                ],
                if (widget.preselectedVehicleId == null) ...[
                  SearchableVehicleField(
                    vehicles: widget.vehicles,
                    selectedVehicleId: _selectedVehicleId,
                    onSelected: (id) =>
                        setState(() => _selectedVehicleId = id),
                  ),
                  const SizedBox(height: 16),
                ],
                AppDropdown<String>(
                  label: 'Document Type *',
                  value: _documentType,
                  items: const [
                    DropdownMenuItem(
                        value: 'REGISTRATION',
                        child: Text('Vehicle Registration')),
                    DropdownMenuItem(
                        value: 'TAX_TOKEN', child: Text('Tax Token')),
                    DropdownMenuItem(
                        value: 'INSURANCE', child: Text('Insurance Policy')),
                    DropdownMenuItem(
                        value: 'FITNESS_CERTIFICATE',
                        child: Text('Fitness Certificate')),
                    DropdownMenuItem(
                        value: 'OTHER',
                        child: Text('Other (Specify Type)')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _documentType = val);
                    }
                  },
                ),
                if (_documentType == 'OTHER') ...[
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Specify Document Type',
                    hint: 'e.g. Route Permit, Emission Certificate, Toll Pass',
                    controller: _customTypeController,
                    isRequired: true,
                    validator: (val) {
                      if (_documentType == 'OTHER' &&
                          (val == null || val.trim().isEmpty)) {
                        return 'Please enter the document type name';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Document / Policy Number',
                  hint: 'e.g. REG-884920, INS-99210-X',
                  controller: _docNumberController,
                ),
                const SizedBox(height: 16),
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.calendar_today_rounded,
                                size: 16),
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
                          const Text('Expiry Date', style: AppTextStyles.label),
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            icon: const Icon(Icons.event_busy_rounded,
                                size: 16, color: AppColors.primary),
                            label: Text(
                              _expiryDate != null
                                  ? '${_expiryDate!.year}-${_expiryDate!.month.toString().padLeft(2, '0')}-${_expiryDate!.day.toString().padLeft(2, '0')}'
                                  : 'Select Expiry Date',
                              style: AppTextStyles.bodyText.copyWith(
                                color: _expiryDate == null
                                    ? AppColors.gray600
                                    : AppColors.charcoal,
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
                _buildFileUploadBox(),
                const SizedBox(height: 16),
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

  Widget _buildFileUploadBox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Upload Document File (PDF / Image)',
            style: AppTextStyles.fieldLabel),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.tableHeaderBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _pickedFile != null
                  ? AppColors.corporateBlue
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _pickedFile != null
                    ? Icons.description_rounded
                    : Icons.cloud_upload_outlined,
                color: _pickedFile != null
                    ? AppColors.corporateBlue
                    : AppColors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _pickedFile != null
                          ? _pickedFile!.name
                          : 'No file selected (optional)',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: _pickedFile != null
                            ? FontWeight.w600
                            : FontWeight.normal,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _pickedFile != null
                          ? 'Size: ${_pickedFile!.formattedSize}'
                          : 'Supports PDF, PNG, JPG, DOC/DOCX',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              if (_pickedFile != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded,
                      size: 18, color: AppColors.red),
                  tooltip: 'Remove file',
                  onPressed: () => setState(() => _pickedFile = null),
                ),
              OutlinedButton.icon(
                onPressed: _browseFile,
                icon: const Icon(Icons.folder_open_rounded, size: 16),
                label: Text(_pickedFile != null ? 'Change' : 'Choose File'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
