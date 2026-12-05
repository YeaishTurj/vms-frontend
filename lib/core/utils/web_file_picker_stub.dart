import 'dart:typed_data';

import 'web_file_picker.dart';

Future<PickedDocumentFile?> pickDocumentFile({
  String accept = '.pdf,.png,.jpg,.jpeg,.doc,.docx',
}) async =>
    null;

void downloadDocumentBytes(
  Uint8List bytes,
  String fileName, {
  String? mimeType,
}) {}

void viewDocumentBytes(
  Uint8List bytes, {
  String? mimeType,
}) {}
