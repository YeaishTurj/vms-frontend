import 'maintenance_record.dart';
import 'vehicle_document.dart';

/// Aggregated fleet metrics and statistics for the executive dashboard.
class DashboardSummary {
  final int totalVehicles;
  final int activeVehicles;
  final int inactiveVehicles;
  final int maintenanceVehicles;

  final int totalDrivers;
  final int activeDrivers;
  final int assignedDrivers;
  final int unassignedDrivers;

  final int totalDocuments;
  final int expiredDocuments;
  final int expiringSoonDocuments;
  final int validDocuments;

  final int totalMaintenanceRecords;
  final double totalMaintenanceCost;
  final int inProgressMaintenance;

  final List<MaintenanceRecord> recentMaintenance;
  final List<VehicleDocument> urgentDocuments;

  const DashboardSummary({
    this.totalVehicles = 0,
    this.activeVehicles = 0,
    this.inactiveVehicles = 0,
    this.maintenanceVehicles = 0,
    this.totalDrivers = 0,
    this.activeDrivers = 0,
    this.assignedDrivers = 0,
    this.unassignedDrivers = 0,
    this.totalDocuments = 0,
    this.expiredDocuments = 0,
    this.expiringSoonDocuments = 0,
    this.validDocuments = 0,
    this.totalMaintenanceRecords = 0,
    this.totalMaintenanceCost = 0.0,
    this.inProgressMaintenance = 0,
    this.recentMaintenance = const [],
    this.urgentDocuments = const [],
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    double totalCost = 0.0;
    if (json['totalMaintenanceCost'] != null) {
      if (json['totalMaintenanceCost'] is num) {
        totalCost = (json['totalMaintenanceCost'] as num).toDouble();
      } else {
        totalCost = double.tryParse(json['totalMaintenanceCost'].toString()) ?? 0.0;
      }
    }

    final recentMaintList = (json['recentMaintenance'] as List<dynamic>? ?? [])
        .map((e) => MaintenanceRecord.fromJson(e as Map<String, dynamic>))
        .toList();

    final urgentDocsList = (json['urgentDocuments'] as List<dynamic>? ?? [])
        .map((e) => VehicleDocument.fromJson(e as Map<String, dynamic>))
        .toList();

    return DashboardSummary(
      totalVehicles: json['totalVehicles'] as int? ?? 0,
      activeVehicles: json['activeVehicles'] as int? ?? 0,
      inactiveVehicles: json['inactiveVehicles'] as int? ?? 0,
      maintenanceVehicles: json['maintenanceVehicles'] as int? ?? 0,
      totalDrivers: json['totalDrivers'] as int? ?? 0,
      activeDrivers: json['activeDrivers'] as int? ?? 0,
      assignedDrivers: json['assignedDrivers'] as int? ?? 0,
      unassignedDrivers: json['unassignedDrivers'] as int? ?? 0,
      totalDocuments: json['totalDocuments'] as int? ?? 0,
      expiredDocuments: json['expiredDocuments'] as int? ?? 0,
      expiringSoonDocuments: json['expiringSoonDocuments'] as int? ?? 0,
      validDocuments: json['validDocuments'] as int? ?? 0,
      totalMaintenanceRecords: json['totalMaintenanceRecords'] as int? ?? 0,
      totalMaintenanceCost: totalCost,
      inProgressMaintenance: json['inProgressMaintenance'] as int? ?? 0,
      recentMaintenance: recentMaintList,
      urgentDocuments: urgentDocsList,
    );
  }
}
