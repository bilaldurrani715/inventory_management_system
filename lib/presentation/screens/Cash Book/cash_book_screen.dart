import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/data/daos/cash_book_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_segmented_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;
final NumberFormat _currency =
NumberFormat.decimalPattern('en_PK');

/* ========================= CASH BOOK SCREEN ========================= */

class CashBookScreen extends StatefulWidget {
  const CashBookScreen({super.key});

  @override
  State<CashBookScreen> createState() => _CashBookScreenState();
}

class _CashBookScreenState extends State<CashBookScreen> {
  double cashIn = 0;
  double cashOut = 0;
  double balance = 0;

  List<Map<String, dynamic>> entries = [];
  bool loading = true;

  String filterType = 'all'; // all | in | out
  DateTime? singleDate;
  DateTimeRange? range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /* ========================= DATA ========================= */

  Future<void> _load() async {
    DateTime? from;
    DateTime? to;

    if (singleDate != null) {
      from = DateTime(singleDate!.year, singleDate!.month, singleDate!.day);
      to = DateTime(
          singleDate!.year, singleDate!.month, singleDate!.day, 23, 59, 59);
    } else if (range != null) {
      from = range!.start;
      to = DateTime(
        range!.end.year,
        range!.end.month,
        range!.end.day,
        23,
        59,
        59,
      );
    }

    final summary = await CashBookDao.getSummary(from: from, to: to);

    entries = await CashBookDao.getEntries(
      type: filterType == 'all' ? null : filterType,
      from: from,
      to: to,
    );

    if (!mounted) return;
    setState(() {
      cashIn = summary['in']!;
      cashOut = summary['out']!;
      balance = summary['balance']!;
      loading = false;
    });
  }

  void _clearAllFilters() {
    setState(() {
      filterType = 'all';
      singleDate = null;
      range = null;
    });
    _load();
  }

  /* ========================= DATE HELPERS ========================= */

  Future<void> _pickRange() async {
    final now = DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2010),
      lastDate: DateTime(now.year + 1),
      initialDateRange: range ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
      helpText: 'Select period',
    );

    if (picked != null) {
      setState(() {
        range = picked;
        singleDate = null;
      });
      _load();
    }
  }

  void _setToday() {
    setState(() {
      singleDate = DateTime.now();
      range = null;
    });
    _load();
  }

  String _rangeLabel() {
    if (singleDate != null) return _fmt(singleDate!);
    if (range != null) {
      return '${_fmt(range!.start)} → ${_fmt(range!.end)}';
    }
    return 'All Time';
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.cashBook),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.cashBook),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cash Book',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 16),

                      /// SUMMARY (RESPONSIVE)
                      LayoutBuilder(
                        builder: (_, c) {
                          final isSmall = c.maxWidth < 600;
                          return isSmall
                              ? Column(
                            children: [
                              _stat(context, 'Cash In', cashIn, true),
                              const SizedBox(height: 12),
                              _stat(context, 'Cash Out', cashOut, false)
                            ],
                          )
                              : Row(
                            children: [
                              Expanded(
                                  child: _stat(context, 'Cash In', cashIn, true)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: _stat(context, 'Cash Out', cashOut, false)),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 24),

                      /// FILTERS (RESPONSIVE)
                      LayoutBuilder(
                        builder: (_, c) {
                          final isSmall = c.maxWidth < 700;
                          return isSmall
                              ? Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: _filterWidgets(),
                          )
                              : Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            children: _filterWidgets(),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      /// TABLE / LIST
                      Expanded(child: _table()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /* ========================= WIDGETS ========================= */

  List<Widget> _filterWidgets() => [
        _typeFilter(),


    AppButton(
      text: 'Today',
      onPressed: _setToday,
      variant: AppButtonVariant.outline,
    ),
    AppButton(
      icon: Icons.clear,
      text: 'Clear Filters',
      onPressed: _clearAllFilters,
      variant: AppButtonVariant.outline,
    ),
    if (filterType != 'all' || singleDate != null || range != null)
      AppButton(
        text: 'Clear Filters',
        icon: Icons.clear,
        variant: AppButtonVariant.text,
        onPressed: _clearAllFilters,
      )
  ];

  Widget _typeFilter() {
    return AppSegmentedButton<String>(
      selected: {filterType},
      segments: const [
        ButtonSegment(value: 'all', label: Text('All')),
        ButtonSegment(value: 'in', label: Text('Cash In')),
        ButtonSegment(value: 'out', label: Text('Cash Out')),
      ],
      onSelectionChanged: (value) {
        setState(() => filterType = value);
        _load();
      },
    );
  }

  Widget _stat(
      BuildContext context,
      String label,
      double value,
      bool isPositive,
      ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final valueColor = isPositive
        ? scheme.primary
        : scheme.error;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Rs ${_currency.format(value)}',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _table() {
    final scheme = Theme.of(context).colorScheme;
    if (entries.isEmpty) {
      return const Center(child: Text('No cash entries'));
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        itemCount: entries.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final e = entries[i];
          final isIn = e['type'] == 'in';

          return ListTile(
            leading: Icon(
              isIn ? Icons.call_received : Icons.call_made,

            color: isIn ? scheme.primary : scheme.error,
            ),
            title: Text(
              'Rs ${_currency.format(e['amount'])}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(e['transaction_type'] ?? 'Cash'),
            trailing: Text(
              e['created_at'].toString().split('T').first,
            ),
          );
        },
      ),
    );
  }
}
