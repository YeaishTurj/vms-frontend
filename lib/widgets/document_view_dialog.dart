import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/utils/web_file_picker.dart';
import '../data/services/api_exception.dart';
import '../data/services/document_api_service.dart';
import '../models/vehicle_document.dart';

/// Compact 32x32 table action button that opens [DocumentViewDialog].
class DocumentViewActionButton extends StatelessWidget {
  final VehicleDocument document;

  const DocumentViewActionButton({super.key, required this.document});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'View Document',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => DocumentViewDialog.show(context, document: document),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.actionEditBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.actionEditBorder),
            ),
            child: const Icon(
              Icons.visibility_outlined,
              color: AppColors.corporateBlue,
              size: 16,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared dialog to inspect a vehicle document's metadata and preview,
/// open in a new tab, or download its uploaded file.
class DocumentViewDialog extends StatefulWidget {
  final VehicleDocument document;

  const DocumentViewDialog({super.key, required this.document});

  static Future<void> show(
    BuildContext context, {
    required VehicleDocument document,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => DocumentViewDialog(document: document),
    );
  }

  @override
  State<DocumentViewDialog> createState() => _DocumentViewDialogState();
}

class _DocumentViewDialogState extends State<DocumentViewDialog> {
  final DocumentApiService _documentService = DocumentApiService();

  Uint8List? _fileBytes;
  bool _isLoadingFile = false;
  String? _fileError;

  bool get _hasUploadedFile =>
      widget.document.filePath != null &&
      widget.document.filePath!.trim().isNotEmpty;

  String get _effectiveMimeType {
    final provided = widget.document.fileType;
    if (provided != null &&
        provided.isNotEmpty &&
        provided != 'application/octet-stream') {
      return provided;
    }
    final name = (widget.document.fileName ?? '').toLowerCase();
    if (name.endsWith('.pdf')) return 'application/pdf';
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    if (name.endsWith('.webp')) return 'image/webp';
    return 'application/octet-stream';
  }

  bool get _isImageFile => _effectiveMimeType.startsWith('image/');
  bool get _isPdfFile => _effectiveMimeType == 'application/pdf';

  @override
  void initState() {
    super.initState();
    if (_hasUploadedFile) {
      _loadFileBytes();
    }
  }

  Future<void> _loadFileBytes() async {
    setState(() {
      _isLoadingFile = true;
      _fileError = null;
    });
    try {
      final bytes = await _documentService.downloadFileBytes(widget.document.id);
      if (!mounted) return;
      setState(() {
        _fileBytes = bytes;
        _isLoadingFile = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fileError = e is ApiException ? e.message : e.toString();
        _isLoadingFile = false;
      });
    }
  }

  Future<void> _openInNewTab() async {
    if (_fileBytes == null) {
      await _loadFileBytes();
    }
    if (_fileBytes == null) return;
    viewDocumentBytes(_fileBytes!, mimeType: _effectiveMimeType);
  }

  Future<void> _downloadFile() async {
    if (_fileBytes == null) {
      await _loadFileBytes();
    }
    if (_fileBytes == null) return;
    downloadDocumentBytes(
      _fileBytes!,
      widget.document.fileName ?? 'document_${widget.document.id}',
      mimeType: _effectiveMimeType,
    );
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
      default:
        return type.replaceAll('_', ' ');
    }
  }

  String _formatDate(DateTime? date, {String fallback = '—'}) {
    if (date == null) return fallback;
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _formatFileSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _expiryStatusText(VehicleDocument doc) {
    final days = doc.daysUntilExpiry;
    if (doc.expiryStatus == DocumentExpiryStatus.expired && days != null) {
      return 'Expired (${days.abs()} d ago)';
    }
    if (doc.expiryStatus == DocumentExpiryStatus.expiringSoon && days != null) {
      return 'Expires in $days d';
    }
    if (doc.expiryStatus == DocumentExpiryStatus.valid && days != null) {
      return 'Valid ($days d)';
    }
    return doc.expiryStatus.label;
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;

    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.plateBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.plateBorder),
            ),
            child: const Icon(
              Icons.description_outlined,
              color: AppColors.deepBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDocType(doc.documentType),
                  style: AppTextStyles.h3.copyWith(color: AppColors.deepBlue),
                ),
                const SizedBox(height: 2),
                Text(
                  'Vehicle ${doc.vehicleNumber}',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: doc.expiryStatus.backgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _expiryStatusText(doc),
              style: TextStyle(
                color: doc.expiryStatus.color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: AppColors.gray500),
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Close',
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(color: AppColors.border, height: 1),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.tableHeaderBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(
                      'Document / Policy #',
                      doc.documentNumber ?? '—',
                      isMonospace: true,
                    ),
                    const SizedBox(height: 10),
                    _buildDetailRow('Issue Date', _formatDate(doc.issueDate)),
                    const SizedBox(height: 10),
                    _buildDetailRow(
                      'Expiry Date',
                      _formatDate(doc.expiryDate, fallback: 'No Expiry'),
                      valueColor: doc.expiryStatus == DocumentExpiryStatus.expired
                          ? AppColors.red
                          : (doc.expiryStatus ==
                                  DocumentExpiryStatus.expiringSoon
                              ? AppColors.amber
                              : AppColors.charcoal),
                    ),
                    if (doc.notes != null && doc.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _buildDetailRow('Notes / Remarks', doc.notes!.trim()),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Attached Document File',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              _buildFilePreviewSection(doc),
            ],
          ),
        ),
      ),
      actions: [
        if (_hasUploadedFile) ...[
          OutlinedButton.icon(
            onPressed: _isLoadingFile ? null : _downloadFile,
            icon: const Icon(Icons.download_rounded, size: 17),
            label: const Text('Download'),
          ),
          ElevatedButton.icon(
            onPressed: _isLoadingFile ? null : _openInNewTab,
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text('Open in New Tab'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.corporateBlue,
              foregroundColor: AppColors.white,
            ),
          ),
        ],
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isMonospace = false,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(color: AppColors.gray600),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.charcoal,
              fontFamily: isMonospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilePreviewSection(VehicleDocument doc) {
    if (!_hasUploadedFile) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.gray100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: AppColors.gray500,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                doc.fileName != null
                    ? 'Metadata record only (${doc.fileName}). No file binary is stored on the server for this record; upload a PDF or image to preview it here.'
                    : 'No file attached to this document record.',
                style: AppTextStyles.caption.copyWith(color: AppColors.gray700),
              ),
            ),
          ],
        ),
      );
    }

    final sizeLabel = _formatFileSize(doc.fileSize);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.blueBg.withOpacity(0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.actionEditBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                _isPdfFile
                    ? Icons.picture_as_pdf_rounded
                    : (_isImageFile
                        ? Icons.image_outlined
                        : Icons.insert_drive_file_outlined),
                color: _isPdfFile ? AppColors.red : AppColors.deepBlue,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.fileName ?? 'Uploaded Document',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (sizeLabel.isNotEmpty)
                      Text(
                        '$sizeLabel • $_effectiveMimeType',
                        style: AppTextStyles.caption,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (_isLoadingFile) ...[
            const SizedBox(height: 16),
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ] else if (_fileError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.redBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.actionDeleteBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.red,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Unable to load file preview: $_fileError',
                      style: const TextStyle(fontSize: 12, color: AppColors.red),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadFileBytes,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ] else if (_fileBytes != null && _isImageFile) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 280),
                color: AppColors.white,
                child: InteractiveViewer(
                  child: Image.memory(
                    _fileBytes!,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ] else if (_fileBytes != null && _isPdfFile) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 18,
                    color: AppColors.green,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'PDF is ready. Click "Open in New Tab" to view or "Download" to save.',
                      style: AppTextStyles.caption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
