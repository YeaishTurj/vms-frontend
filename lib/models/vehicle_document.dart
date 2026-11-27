import 'package:flutter/material.dart';

enum DocumentExpiryStatus {
  expired('Expired', Color(0xFFD32F2F), Color(0xFFFFEBEE)),
  expiringSoon('Expiring Soon', Color(0xFFE65100), Color(0xFFFFF3E0)),
  valid('Valid', Color(0xFF2E7D32), Color(0xFFE8F5E9)),
  noExpiry('No Expiry', Color(0xFF6B7280), Color(0xFFF3F4F6));

  final String label;
  final Color color;
  final Color backgroundColor;

  const DocumentExpiryStatus(this.label, this.color, this.backgroundColor);

  static DocumentExpiryStatus fromString(String? val) {
    switch (val?.toUpperCase()) {
      case 'EXPIRED':
        return DocumentExpiryStatus.expired;
      case 'EXPIRING_SOON':
        return DocumentExpiryStatus.expiringSoon;
      case 'VALID':
        return DocumentExpiryStatus.valid;
      default:
        return DocumentExpiryStatus.noExpiry;
    }
  }
}

/// Model representing a vehicle document (Registration, Tax Token, Insurance, Fitness Certificate).
class VehicleDocument {
  final String id;
  final String vehicleId;
  final String vehicleNumber;
  final String documentType;
  final String? documentNumber;
  final DateTime? issueDate;
  final DateTime? expiryDate;
  final String? fileName;
  final String? filePath;
  final String? fileType;
  final int? fileSize;
  final String? notes;
  final DocumentExpiryStatus expiryStatus;
  final int? daysUntilExpiry;

  const VehicleDocument({
    required this.id,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.documentType,
    this.documentNumber,
    this.issueDate,
    this.expiryDate,
    this.fileName,
    this.filePath,
    this.fileType,
    this.fileSize,
    this.notes,
    required this.expiryStatus,
    this.daysUntilExpiry,
  });

  factory VehicleDocument.fromJson(Map<String, dynamic> json) {
    DateTime? issue;
    if (json['issueDate'] != null) {
      issue = DateTime.tryParse(json['issueDate'].toString());
    }
    DateTime? expiry;
    if (json['expiryDate'] != null) {
      expiry = DateTime.tryParse(json['expiryDate'].toString());
    }

    return VehicleDocument(
      id: json['id'] != null ? json['id'].toString() : '',
      vehicleId: json['vehicleId'] != null ? json['vehicleId'].toString() : '',
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      documentType: json['documentType'] as String? ?? 'OTHER',
      documentNumber: json['documentNumber'] as String?,
      issueDate: issue,
      expiryDate: expiry,
      fileName: json['fileName'] as String?,
      filePath: json['filePath'] as String?,
      fileType: json['fileType'] as String?,
      fileSize: json['fileSize'] as int?,
      notes: json['notes'] as String?,
      expiryStatus: DocumentExpiryStatus.fromString(json['expiryStatus'] as String?),
      daysUntilExpiry: json['daysUntilExpiry'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'documentType': documentType,
      'documentNumber': documentNumber,
      'issueDate': issueDate?.toIso8601String().split('T').first,
      'expiryDate': expiryDate?.toIso8601String().split('T').first,
      'fileName': fileName,
      'notes': notes,
    };
  }

  static const List<String> commonDocumentTypes = [
    'REGISTRATION',
    'TAX_TOKEN',
    'INSURANCE',
    'FITNESS_CERTIFICATE',
    'OTHER',
  ];

  static String formatType(String type) {
    switch (type.toUpperCase()) {
      case 'REGISTRATION':
        return 'Registration';
      case 'TAX_TOKEN':
        return 'Tax Token';
      case 'INSURANCE':
        return 'Insurance';
      case 'FITNESS_CERTIFICATE':
        return 'Fitness Certificate';
      default:
        return 'Other Document';
    }
  }
}
