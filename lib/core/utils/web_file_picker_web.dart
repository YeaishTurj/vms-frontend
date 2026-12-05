// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'web_file_picker.dart';

Future<PickedDocumentFile?> pickDocumentFile({
  String accept = '.pdf,.png,.jpg,.jpeg,.doc,.docx',
}) async {
  final completer = Completer<PickedDocumentFile?>();
  final uploadInput = html.FileUploadInputElement()..accept = accept;
  uploadInput.style.display = 'none';
  html.document.body?.append(uploadInput);

  void cleanup() {
    uploadInput.remove();
  }

  uploadInput.onChange.listen((_) {
    final files = uploadInput.files;
    if (files == null || files.isEmpty) {
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
      return;
    }

    final file = files.first;
    final reader = html.FileReader();
    reader.readAsArrayBuffer(file);
    reader.onLoadEnd.listen((_) {
      cleanup();
      final result = reader.result;
      if (result is ByteBuffer) {
        if (!completer.isCompleted) {
          completer.complete(
            PickedDocumentFile(
              name: file.name,
              bytes: Uint8List.view(result),
              mimeType: file.type.isNotEmpty ? file.type : null,
            ),
          );
        }
      } else if (result is Uint8List) {
        if (!completer.isCompleted) {
          completer.complete(
            PickedDocumentFile(
              name: file.name,
              bytes: result,
              mimeType: file.type.isNotEmpty ? file.type : null,
            ),
          );
        }
      } else {
        if (!completer.isCompleted) completer.complete(null);
      }
    });
    reader.onError.listen((_) {
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
    });
  });

  uploadInput.click();
  return completer.future;
}

void downloadDocumentBytes(
  Uint8List bytes,
  String fileName, {
  String? mimeType,
}) {
  final blob = html.Blob([bytes], mimeType ?? 'application/octet-stream');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', fileName)
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}

void viewDocumentBytes(
  Uint8List bytes, {
  String? mimeType,
}) {
  final blob = html.Blob([bytes], mimeType ?? 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
  Future<void>.delayed(const Duration(seconds: 60), () {
    html.Url.revokeObjectUrl(url);
  });
}
