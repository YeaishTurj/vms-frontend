import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Operational status for a vehicle in the VMS fleet.
enum VehicleStatus {
  active('Active', AppColors.green, AppColors.greenBg),
  inactive('Inactive', AppColors.red, AppColors.redBg),
  underMaintenance('Under Maintenance', AppColors.amber, AppColors.amberBg);

  final String label;
  final Color color;
  final Color backgroundColor;

  const VehicleStatus(this.label, this.color, this.backgroundColor);

  static VehicleStatus fromString(String val) {
    switch (val.toLowerCase().replaceAll(' ', '')) {
      case 'active':
        return VehicleStatus.active;
      case 'inactive':
        return VehicleStatus.inactive;
      case 'undermaintenance':
      case 'maintenance':
        return VehicleStatus.underMaintenance;
      default:
        return VehicleStatus.active;
    }
  }
}

/// Core Vehicle Entity Model extended with assigned Driver details.
class Vehicle {
  final String id;
  final String vehicleNumber;
  final String company;
  final String type;
  final String brand;
  final String model;
  final VehicleStatus status;
  final String? driverId;
  final String? driverName;
  final String? driverLicense;
  final String? driverPhone;

  const Vehicle({
    required this.id,
    required this.vehicleNumber,
    required this.company,
    required this.type,
    required this.brand,
    required this.model,
    required this.status,
    this.driverId,
    this.driverName,
    this.driverLicense,
    this.driverPhone,
  });

  /// Factory constructor to deserialize a Vehicle from backend JSON payload.
  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: json['id'] != null ? json['id'].toString() : '',
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      company: json['company'] as String? ?? '',
      type: json['type'] as String? ?? 'Sedan',
      brand: json['brand'] as String? ?? '',
      model: json['model'] as String? ?? '',
      status: VehicleStatus.fromString(json['status'] as String? ?? 'Active'),
      driverId: json['driverId'] != null ? json['driverId'].toString() : null,
      driverName: json['driverName'] as String?,
      driverLicense: json['driverLicense'] as String?,
      driverPhone: json['driverPhone'] as String?,
    );
  }

  /// Serializes the Vehicle entity into a JSON payload for backend requests.
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'vehicleNumber': vehicleNumber,
      'company': company,
      'type': type,
      'brand': brand,
      'model': model,
      'status': status.label,
    };
    if (driverId != null && driverId!.isNotEmpty) {
      map['driverId'] = int.tryParse(driverId!);
    }
    return map;
  }

  String get displayName => '$brand $model';

  bool get hasDriver => driverId != null && driverId!.isNotEmpty;

  Vehicle copyWith({
    String? id,
    String? vehicleNumber,
    String? company,
    String? type,
    String? brand,
    String? model,
    VehicleStatus? status,
    String? driverId,
    String? driverName,
    String? driverLicense,
    String? driverPhone,
  }) {
    return Vehicle(
      id: id ?? this.id,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      company: company ?? this.company,
      type: type ?? this.type,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      status: status ?? this.status,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverLicense: driverLicense ?? this.driverLicense,
      driverPhone: driverPhone ?? this.driverPhone,
    );
  }

  // Predefined vehicle types for clean dropdown selection
  static const List<String> commonTypes = [
    'Sedan',
    'SUV',
    'Truck',
    'Van',
    'Bus',
    'Pickup',
    'Motorcycle',
  ];

  // Common corporate companies for quick autocomplete / selection
  static const List<String> commonCompanies = [
    'Apex Logistics',
    'Metro Express',
    'Global Transit',
    'Prime Fleet',
    'City Dispatch',
    'Eco Courier',
    'Stark Industries',
  ];
}
