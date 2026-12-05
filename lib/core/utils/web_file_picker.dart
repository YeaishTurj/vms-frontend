import 'dart:typed_data';

import 'web_file_picker_stub.dart'
    if (dart.library.html) 'web_file_picker_web.dart' as impl;

/// Cross-platform representation of a picked document file.
class PickedDocumentFile {
  final String name;
  final Uint8List bytes;
  final String? mimeType;

  const PickedDocumentFile({
    required this.name,
    required this.bytes,
    this.mimeType,
  });

  String get formattedSize {
    if (bytes.length < 1024) return '${bytes.length} B';
    if (bytes.length < 1024 * 1024) {
      return '${(bytes.length / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes.length / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Opens a file chooser on Flutter Web (returns null on non-web or cancel).
Future<PickedDocumentFile?> pickDocumentFile({
  String accept = '.pdf,.png,.jpg,.jpeg,.doc,.docx',
}) =>
    impl.pickDocumentFile(accept: accept);

/// Triggers a browser download for raw file bytes on Flutter Web.
void downloadDocumentBytes(
  Uint8List bytes,
  String fileName, {
  String? mimeType,
}) =>
    impl.downloadDocumentBytes(bytes, fileName, mimeType: mimeType);

/// Opens raw document bytes in a new browser tab on Flutter Web.
void viewDocumentBytes(
  Uint8List bytes, {
  String? mimeType,
}) =>
    impl.viewDocumentBytes(bytes, mimeType: mimeType);
