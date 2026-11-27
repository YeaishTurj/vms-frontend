/// Model representing an authorized fleet driver.
class Driver {
  final String id;
  final String fullName;
  final String licenseNumber;
  final String phone;
  final String? email;
  final String status; // ACTIVE, INACTIVE, ON_LEAVE, SUSPENDED
  final int? experienceYears;
  final DateTime? licenseExpiryDate;
  final String? address;
  final String? assignedVehicleId;
  final String? assignedVehicleNumber;

  const Driver({
    required this.id,
    required this.fullName,
    required this.licenseNumber,
    required this.phone,
    this.email,
    required this.status,
    this.experienceYears,
    this.licenseExpiryDate,
    this.address,
    this.assignedVehicleId,
    this.assignedVehicleNumber,
  });

  bool get isAssigned => assignedVehicleId != null && assignedVehicleId!.isNotEmpty;

  factory Driver.fromJson(Map<String, dynamic> json) {
    DateTime? expiryDate;
    if (json['licenseExpiryDate'] != null) {
      expiryDate = DateTime.tryParse(json['licenseExpiryDate'].toString());
    }

    return Driver(
      id: json['id'] != null ? json['id'].toString() : '',
      fullName: json['fullName'] as String? ?? '',
      licenseNumber: json['licenseNumber'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      experienceYears: json['experienceYears'] as int?,
      licenseExpiryDate: expiryDate,
      address: json['address'] as String?,
      assignedVehicleId: json['assignedVehicleId'] != null ? json['assignedVehicleId'].toString() : null,
      assignedVehicleNumber: json['assignedVehicleNumber'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'licenseNumber': licenseNumber,
      'phone': phone,
      'email': email,
      'status': status,
      'experienceYears': experienceYears,
      'licenseExpiryDate': licenseExpiryDate?.toIso8601String().split('T').first,
      'address': address,
    };
  }

  Driver copyWith({
    String? id,
    String? fullName,
    String? licenseNumber,
    String? phone,
    String? email,
    String? status,
    int? experienceYears,
    DateTime? licenseExpiryDate,
    String? address,
    String? assignedVehicleId,
    String? assignedVehicleNumber,
  }) {
    return Driver(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      status: status ?? this.status,
      experienceYears: experienceYears ?? this.experienceYears,
      licenseExpiryDate: licenseExpiryDate ?? this.licenseExpiryDate,
      address: address ?? this.address,
      assignedVehicleId: assignedVehicleId ?? this.assignedVehicleId,
      assignedVehicleNumber: assignedVehicleNumber ?? this.assignedVehicleNumber,
    );
  }
}
