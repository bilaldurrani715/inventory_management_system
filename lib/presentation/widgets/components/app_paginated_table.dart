import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

class AppPaginatedTable<T> extends StatefulWidget {
  final List<DataColumn> columns;
  final List<T> items;
  final DataRow Function(T item) buildRow;
  final int initialRowsPerPage;
  final List<DataRow>? footerRows;
  final WidgetStateProperty<Color?>? headingRowColor;
  final double? columnSpacing;

  const AppPaginatedTable({
    super.key,
    required this.columns,
    required this.items,
    required this.buildRow,
    this.initialRowsPerPage = 10,
    this.footerRows,
    this.headingRowColor,
    this.columnSpacing,
  });

  @override
  State<AppPaginatedTable<T>> createState() => _AppPaginatedTableState<T>();
}

class _AppPaginatedTableState<T> extends State<AppPaginatedTable<T>> {
  int _currentPage = 0;
  late int _rowsPerPage;

  @override
  void initState() {
    super.initState();
    _rowsPerPage = widget.initialRowsPerPage;
  }

  @override
  void didUpdateWidget(covariant AppPaginatedTable<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != oldWidget.items.length) {
      _currentPage = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalItems = widget.items.length;
    final totalPages = (totalItems / _rowsPerPage).ceil();

    if (_currentPage >= totalPages && totalPages > 0) {
      _currentPage = totalPages - 1;
    }

    final startIndex = _currentPage * _rowsPerPage;
    final paginatedItems = widget.items
        .skip(startIndex)
        .take(_rowsPerPage)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        Widget tableContent = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: widget.columnSpacing,
            headingRowColor: widget.headingRowColor,
            columns: widget.columns,
            rows: [
              ...paginatedItems.map(widget.buildRow),
              if (widget.footerRows != null) ...widget.footerRows!,
            ],
          ),
        );

        if (constraints.hasBoundedHeight) {
          tableContent = Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: tableContent,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            tableContent,
            if (totalItems > _rowsPerPage) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Rows per page:',
                          style: TextStyle(
                            color: AppColors.textLight,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          value: _rowsPerPage,
                          underline: const SizedBox(),
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 13,
                          ),
                          icon: const Icon(
                            Icons.arrow_drop_down,
                            color: AppColors.textLight,
                          ),
                          items: [10, 20, 50, 100]
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e,
                                  child: Text('$e'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _rowsPerPage = v;
                                _currentPage = 0;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Text(
                      '${startIndex + 1}-${(startIndex + _rowsPerPage).clamp(0, totalItems)} of $totalItems',
                      style: const TextStyle(
                        color: AppColors.textLight,
                        fontSize: 13,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.chevron_left,
                            color: AppColors.textLight,
                          ),
                          onPressed: _currentPage > 0
                              ? () => setState(() => _currentPage--)
                              : null,
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.chevron_right,
                            color: AppColors.textLight,
                          ),
                          onPressed: _currentPage < totalPages - 1
                              ? () => setState(() => _currentPage++)
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
