import 'package:flutter/material.dart';

enum MaintenanceStatus {
  completed('Completed', Color(0xFF2E7D32), Color(0xFFE8F5E9)),
  inProgress('In Progress', Color(0xFFE65100), Color(0xFFFFF3E0)),
  scheduled('Scheduled', Color(0xFF5B9BD5), Color(0xFFEBF3FA)),
  cancelled('Cancelled', Color(0xFF6B7280), Color(0xFFF3F4F6));

  final String label;
  final Color color;
  final Color backgroundColor;

  const MaintenanceStatus(this.label, this.color, this.backgroundColor);

  static MaintenanceStatus fromString(String? val) {
    switch (val?.toUpperCase()) {
      case 'IN_PROGRESS':
        return MaintenanceStatus.inProgress;
      case 'SCHEDULED':
        return MaintenanceStatus.scheduled;
      case 'CANCELLED':
        return MaintenanceStatus.cancelled;
      default:
        return MaintenanceStatus.completed;
    }
  }
}

/// Model representing a maintenance or servicing event.
class MaintenanceRecord {
  final String id;
  final String vehicleId;
  final String vehicleNumber;
  final String? vehicleBrand;
  final String? vehicleModel;
  final DateTime maintenanceDate;
  final String maintenanceType;
  final double cost;
  final String workshop;
  final String? notes;
  final MaintenanceStatus status;

  const MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.vehicleNumber,
    this.vehicleBrand,
    this.vehicleModel,
    required this.maintenanceDate,
    required this.maintenanceType,
    required this.cost,
    required this.workshop,
    this.notes,
    required this.status,
  });

  factory MaintenanceRecord.fromJson(Map<String, dynamic> json) {
    DateTime date = DateTime.now();
    if (json['maintenanceDate'] != null) {
      date = DateTime.tryParse(json['maintenanceDate'].toString()) ?? DateTime.now();
    }

    double parsedCost = 0.0;
    if (json['cost'] != null) {
      if (json['cost'] is num) {
        parsedCost = (json['cost'] as num).toDouble();
      } else {
        parsedCost = double.tryParse(json['cost'].toString()) ?? 0.0;
      }
    }

    return MaintenanceRecord(
      id: json['id'] != null ? json['id'].toString() : '',
      vehicleId: json['vehicleId'] != null ? json['vehicleId'].toString() : '',
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      vehicleBrand: json['vehicleBrand'] as String?,
      vehicleModel: json['vehicleModel'] as String?,
      maintenanceDate: date,
      maintenanceType: json['maintenanceType'] as String? ?? 'SCHEDULED_SERVICE',
      cost: parsedCost,
      workshop: json['workshop'] as String? ?? '',
      notes: json['notes'] as String?,
      status: MaintenanceStatus.fromString(json['status'] as String?),
    );
  }

  String get apiStatus {
    switch (status) {
      case MaintenanceStatus.inProgress:
        return 'IN_PROGRESS';
      case MaintenanceStatus.scheduled:
        return 'SCHEDULED';
      case MaintenanceStatus.cancelled:
        return 'CANCELLED';
      case MaintenanceStatus.completed:
        return 'COMPLETED';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleId': int.tryParse(vehicleId),
      'maintenanceDate': maintenanceDate.toIso8601String().split('T').first,
      'maintenanceType': maintenanceType,
      'cost': cost,
      'workshop': workshop,
      'notes': notes,
      'status': apiStatus,
      'updateVehicleStatusToMaintenance': status == MaintenanceStatus.inProgress,
    };
  }

  static const List<String> commonTypes = [
    'SCHEDULED_SERVICE',
    'OIL_CHANGE',
    'BRAKE_REPAIR',
    'TIRE_REPLACEMENT',
    'ENGINE_TUNE',
    'BATTERY_ELECTRICAL',
    'BODY_WORK',
    'INSPECTION',
    'OTHER',
  ];

  static String formatType(String type) {
    switch (type.toUpperCase()) {
      case 'SCHEDULED_SERVICE':
        return 'Scheduled Service';
      case 'OIL_CHANGE':
        return 'Oil & Filter Change';
      case 'BRAKE_REPAIR':
        return 'Brake Repair';
      case 'TIRE_REPLACEMENT':
        return 'Tire Replacement';
      case 'ENGINE_TUNE':
        return 'Engine Diagnostics';
      case 'BATTERY_ELECTRICAL':
        return 'Battery & Electrical';
      case 'BODY_WORK':
        return 'Body & Collision';
      case 'INSPECTION':
        return 'Safety Inspection';
      default:
        return 'General Service';
    }
  }
}
