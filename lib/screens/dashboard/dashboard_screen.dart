import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../data/models/vehicle.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../data/services/dashboard_api_service.dart';
import '../../models/dashboard_summary.dart';
import '../../models/vehicle_document.dart';
import '../../routing/app_router.dart';
import '../../widgets/app_button.dart';
import '../../widgets/document_view_dialog.dart';
import '../../widgets/status_badge.dart';

/// Clean corporate Dashboard Screen displaying live fleet summary metrics,
/// document expiry tracking alerts, maintenance statistics, and recent fleet activity.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DashboardApiService _dashboardService = DashboardApiService();
  DashboardSummary _summary = const DashboardSummary();
  bool _isLoadingSummary = false;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoadingSummary = true);
    try {
      final summary = await _dashboardService.getSummary();
      if (mounted) {
        setState(() {
          _summary = summary;
          _isLoadingSummary = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingSummary = false);
      }
    }

    // Also populate vehicle repository for recent table
    VehicleRepository().loadDashboardMetrics();
    VehicleRepository().fetchVehicles(page: 0, size: 5);
  }

  @override
  Widget build(BuildContext context) {
    final repository = VehicleRepository();
    final router = AppRouter();
    final isMobile = Responsive.isMobile(context);

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final totalCount = _summary.totalVehicles > 0 ? _summary.totalVehicles : repository.totalCount;
        final activeCount = _summary.activeVehicles > 0 ? _summary.activeVehicles : repository.activeCount;
        final inactiveCount = _summary.inactiveVehicles > 0 ? _summary.inactiveVehicles : repository.inactiveCount;
        final maintenanceCount = _summary.maintenanceVehicles > 0 ? _summary.maintenanceVehicles : repository.maintenanceCount;
        final recentVehicles = repository.vehicles.take(5).toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppConstants.contentPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoadingSummary)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2, color: AppColors.corporateBlue),
                ),
              // Screen Header
              _buildHeader(router, isMobile),
              const SizedBox(height: 24),

              // Row 1: Vehicle Operational Status Cards
              _buildVehicleSummaryGrid(
                totalCount: totalCount,
                activeCount: activeCount,
                inactiveCount: inactiveCount,
                maintenanceCount: maintenanceCount,
              ),
              const SizedBox(height: 20),

              // Row 2: Advanced Fleet Metrics (Document Expiry, Maintenance Spend, Drivers)
              _buildAdvancedMetricsGrid(isMobile),
              const SizedBox(height: 24),

              // Urgent Document Expiry Watchlist
              if (_summary.urgentDocuments.isNotEmpty) ...[
                _buildUrgentDocumentsCard(context, _summary.urgentDocuments, router),
                const SizedBox(height: 24),
              ],

              // Recent Fleet Activity Section
              _buildRecentVehiclesCard(context, recentVehicles, router),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(AppRouter router, bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Fleet Overview & Analytics', style: AppTextStyles.h1),
          const SizedBox(height: 4),
          const Text(
            'Operational readiness, compliance tracking, and service expenditure.',
            style: AppTextStyles.subtitle,
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Register Vehicle',
            icon: Icons.add_rounded,
            variant: AppButtonVariant.primary,
            fullWidth: true,
            onPressed: () => router.navigateTo(AppScreen.registerVehicle),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fleet Overview & Analytics', style: AppTextStyles.h1),
            SizedBox(height: 4),
            Text(
              'Operational readiness, compliance tracking, and service expenditure.',
              style: AppTextStyles.subtitle,
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppColors.corporateBlue),
              tooltip: 'Refresh Dashboard',
              onPressed: _loadDashboardData,
            ),
            const SizedBox(width: 8),
            AppButton(
              label: 'Register Vehicle',
              icon: Icons.add_rounded,
              variant: AppButtonVariant.primary,
              onPressed: () => router.navigateTo(AppScreen.registerVehicle),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVehicleSummaryGrid({
    required int totalCount,
    required int activeCount,
    required int inactiveCount,
    required int maintenanceCount,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final isTablet = constraints.maxWidth >= 540 && constraints.maxWidth < 900;

        double cardWidth;
        if (isDesktop) {
          cardWidth = (constraints.maxWidth - (3 * 16)) / 4;
        } else if (isTablet) {
          cardWidth = (constraints.maxWidth - 16) / 2;
        } else {
          cardWidth = constraints.maxWidth;
        }

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _SummaryCard(
              width: cardWidth,
              title: 'Total Vehicles',
              count: totalCount.toString(),
              icon: Icons.directions_car_filled_rounded,
              color: AppColors.deepBlue,
              bgColor: AppColors.plateBg,
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Active Fleet',
              count: activeCount.toString(),
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.green,
              bgColor: AppColors.greenBg,
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Under Maintenance',
              count: maintenanceCount.toString(),
              icon: Icons.build_circle_outlined,
              color: AppColors.amber,
              bgColor: AppColors.amberBg,
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Inactive Fleet',
              count: inactiveCount.toString(),
              icon: Icons.cancel_outlined,
              color: AppColors.red,
              bgColor: AppColors.redBg,
            ),
          ],
        );
      },
    );
  }

  Widget _buildAdvancedMetricsGrid(bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        final isTablet = constraints.maxWidth >= 540 && constraints.maxWidth < 900;

        double cardWidth;
        if (isDesktop) {
          cardWidth = (constraints.maxWidth - (3 * 16)) / 4;
        } else if (isTablet) {
          cardWidth = (constraints.maxWidth - 16) / 2;
        } else {
          cardWidth = constraints.maxWidth;
        }

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _SummaryCard(
              width: cardWidth,
              title: 'Total Maintenance Spend',
              count: '\$${_summary.totalMaintenanceCost.toStringAsFixed(0)}',
              icon: Icons.attach_money_rounded,
              color: AppColors.corporateBlue,
              bgColor: AppColors.plateBg,
              subtitle: '${_summary.inProgressMaintenance} repairs currently in progress',
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Document Expiry Alerts',
              count: '${_summary.expiredDocuments + _summary.expiringSoonDocuments}',
              icon: Icons.warning_amber_rounded,
              color: _summary.expiredDocuments > 0 ? AppColors.red : AppColors.amber,
              bgColor: _summary.expiredDocuments > 0 ? AppColors.redBg : AppColors.amberBg,
              subtitle: '${_summary.expiredDocuments} expired, ${_summary.expiringSoonDocuments} expiring soon',
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Assigned Drivers',
              count: '${_summary.assignedDrivers} / ${_summary.totalDrivers}',
              icon: Icons.badge_rounded,
              color: AppColors.deepBlue,
              bgColor: AppColors.plateBg,
              subtitle: '${_summary.unassignedDrivers} drivers available for duty',
            ),
            _SummaryCard(
              width: cardWidth,
              title: 'Valid Compliance Docs',
              count: '${_summary.validDocuments} / ${_summary.totalDocuments}',
              icon: Icons.verified_user_outlined,
              color: AppColors.green,
              bgColor: AppColors.greenBg,
              subtitle: 'Registration, Insurance, Fitness',
            ),
          ],
        );
      },
    );
  }

  Widget _buildUrgentDocumentsCard(
    BuildContext context,
    List<VehicleDocument> urgentDocs,
    AppRouter router,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppConstants.cardBorderRadius),
        border: Border.all(color: AppColors.amber.withOpacity(0.4), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.amberBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.notification_important_rounded,
                        size: 16,
                        color: AppColors.amber,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Document Expiry Alerts (Action Required)',
                      style: AppTextStyles.h3,
                    ),
                  ],
                ),
                TextButton.icon(
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.corporateBlue),
                  label: const Text('View All Documents', style: TextStyle(color: AppColors.corporateBlue, fontWeight: FontWeight.bold)),
                  onPressed: () => router.navigateTo(AppScreen.documents),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.border, height: 1),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(AppColors.tableHeaderBg),
              columns: const [
                DataColumn(label: Text('VEHICLE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepBlue))),
                DataColumn(label: Text('DOCUMENT TYPE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepBlue))),
                DataColumn(label: Text('EXPIRY DATE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepBlue))),
                DataColumn(label: Text('URGENCY STATUS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepBlue))),
                DataColumn(label: Text('VIEW', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.deepBlue))),
              ],
              rows: urgentDocs.take(4).map((doc) {
                final isExpired = doc.expiryStatus == DocumentExpiryStatus.expired;
                return DataRow(
                  cells: [
                    DataCell(_buildVehicleNumberBadge(doc.vehicleNumber)),
                    DataCell(Text(doc.documentType.replaceAll('_', ' '), style: AppTextStyles.bodyText)),
                    DataCell(Text(
                      doc.expiryDate != null
                          ? '${doc.expiryDate!.year}-${doc.expiryDate!.month.toString().padLeft(2, '0')}-${doc.expiryDate!.day.toString().padLeft(2, '0')}'
                          : '—',
                      style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.bold),
                    )),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isExpired ? AppColors.redBg : AppColors.amberBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isExpired ? 'EXPIRED' : 'EXPIRING SOON (${doc.daysUntilExpiry ?? 0} days)',
                          style: TextStyle(
                            color: isExpired ? AppColors.red : AppColors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    DataCell(DocumentViewActionButton(document: doc)),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentVehiclesCard(
    BuildContext context,
    List<Vehicle> recentVehicles,
    AppRouter router,
  ) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header with Title and View All Action
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.plateBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: AppColors.deepBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Recent Fleet Vehicles',
                      style: AppTextStyles.h3,
                    ),
                  ],
                ),
                TextButton.icon(
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AppColors.corporateBlue,
                  ),
                  label: const Text(
                    'View All Vehicles',
                    style: TextStyle(
                      color: AppColors.corporateBlue,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  onPressed: () => router.navigateTo(AppScreen.vehicles),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.border, height: 1),

          // Standardized Data Table
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: constraints.maxWidth < 840
                        ? 840
                        : constraints.maxWidth,
                  ),
                  child: DataTable(
                    headingRowColor: MaterialStateProperty.all(
                      AppColors.tableHeaderBg,
                    ),
                    dataRowColor: MaterialStateProperty.resolveWith((states) {
                      if (states.contains(MaterialState.hovered)) {
                        return AppColors.tableHeaderBg;
                      }
                      return AppColors.white;
                    }),
                    headingRowHeight: 48,
                    dataRowMinHeight: 56,
                    dataRowMaxHeight: 60,
                    horizontalMargin: 20,
                    columnSpacing: 24,
                    dividerThickness: 1,
                    columns: const [
                      DataColumn(
                        label: Text(
                          'VEHICLE NUMBER',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'ASSIGNED DRIVER',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'TYPE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'BRAND & MODEL',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'STATUS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'ACTIONS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                    rows: recentVehicles.map((vehicle) {
                      return DataRow(
                        cells: [
                          DataCell(
                            _buildVehicleNumberBadge(vehicle.vehicleNumber),
                          ),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  vehicle.driverName != null ? Icons.person_rounded : Icons.person_off_rounded,
                                  size: 16,
                                  color: vehicle.driverName != null ? AppColors.primary : AppColors.gray400,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  vehicle.driverName ?? 'Unassigned',
                                  style: AppTextStyles.bodyText.copyWith(
                                    fontWeight: vehicle.driverName != null ? FontWeight.w600 : FontWeight.normal,
                                    color: vehicle.driverName != null ? AppColors.charcoal : AppColors.gray600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                vehicle.type,
                                style: const TextStyle(
                                  color: AppColors.charcoal,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              '${vehicle.brand} ${vehicle.model}',
                              style: AppTextStyles.tableCell.copyWith(
                                fontSize: 13,
                              ),
                            ),
                          ),
                          DataCell(StatusBadge(status: vehicle.status)),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Tooltip(
                                  message: 'Vehicle Details',
                                  child: IconButton(
                                    icon: const Icon(Icons.visibility_outlined, size: 18, color: AppColors.corporateBlue),
                                    onPressed: () => router.navigateToVehicleDetails(vehicle),
                                  ),
                                ),
                                Tooltip(
                                  message: 'Edit Vehicle',
                                  child: IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.corporateBlue),
                                    onPressed: () => router.navigateToEditVehicle(vehicle),
                                  ),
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
          ),
        ],
      ),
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
              fontSize: 13,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final double width;
  final String title;
  final String count;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final String? subtitle;

  const _SummaryCard({
    required this.width,
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: AppTextStyles.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            count,
            style: AppTextStyles.h1.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: AppTextStyles.caption.copyWith(color: AppColors.gray600, fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
