import 'package:flutter/material.dart';

import '../core/theme/app_text_styles.dart';

/// Shared enterprise pagination footer matching the Vehicle List screen.
/// Supports dynamic filtered totals, rows-per-page selection (5, 8, 12),
/// and Previous / Next page navigation.
class TablePaginationFooter extends StatelessWidget {
  final int totalElements;
  final int currentPage;
  final int totalPages;
  final int startIndex;
  final int endIndex;
  final int rowsPerPage;
  final String itemLabel;
  final bool isMobile;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<int?> onRowsPerPageChanged;

  const TablePaginationFooter({
    super.key,
    required this.totalElements,
    required this.currentPage,
    required this.totalPages,
    required this.startIndex,
    required this.endIndex,
    required this.rowsPerPage,
    required this.itemLabel,
    required this.isMobile,
    required this.onPrevious,
    required this.onNext,
    required this.onRowsPerPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final startNumber = totalElements == 0 ? 0 : startIndex + 1;
    final safeTotalPages = totalPages > 0 ? totalPages : 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Showing $startNumber to $endIndex of $totalElements $itemLabel',
            style: AppTextStyles.bodySmall,
          ),
          Row(
            children: [
              if (!isMobile) ...[
                const Text('Rows: ', style: AppTextStyles.caption),
                DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: rowsPerPage,
                    items: const [
                      DropdownMenuItem(value: 5, child: Text('5')),
                      DropdownMenuItem(value: 8, child: Text('8')),
                      DropdownMenuItem(value: 12, child: Text('12')),
                    ],
                    onChanged: onRowsPerPageChanged,
                  ),
                ),
                const SizedBox(width: 16),
              ],
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                tooltip: 'Previous Page',
                onPressed: onPrevious,
              ),
              Text(
                'Page ${currentPage + 1} of $safeTotalPages',
                style: AppTextStyles.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                tooltip: 'Next Page',
                onPressed: onNext,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
