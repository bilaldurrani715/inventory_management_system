import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../database/cash_book_dao.dart';
import '../routes/app_routes.dart';
import '../widgets/sidebar.dart';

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
                      const Text(
                        'Cash Book',
                        style: TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),

                      /// SUMMARY (RESPONSIVE)
                      LayoutBuilder(
                        builder: (_, c) {
                          final isSmall = c.maxWidth < 600;
                          return isSmall
                              ? Column(
                            children: [
                              _stat(
                                  'Cash In', cashIn, Colors.green),
                              const SizedBox(height: 12),
                              _stat(
                                  'Cash Out', cashOut, Colors.red),
                            ],
                          )
                              : Row(
                            children: [
                              Expanded(
                                  child: _stat('Cash In', cashIn,
                                      Colors.green)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: _stat('Cash Out', cashOut,
                                      Colors.red)),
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
    DropdownButton<String>(
      value: filterType,
      items: const [
        DropdownMenuItem(value: 'all', child: Text('All')),
        DropdownMenuItem(value: 'in', child: Text('Cash In')),
        DropdownMenuItem(value: 'out', child: Text('Cash Out')),
      ],
      onChanged: (v) {
        filterType = v!;
        _load();
      },
    ),
    OutlinedButton(
      onPressed: _setToday,
      child: const Text('Today'),
    ),
    OutlinedButton.icon(
      icon: const Icon(Icons.date_range),
      label: Text(_rangeLabel()),
      onPressed: _pickRange,
    ),
    if (filterType != 'all' || singleDate != null || range != null)
      TextButton.icon(
        onPressed: _clearAllFilters,
        icon: const Icon(Icons.clear, size: 18),
        label: const Text('Clear Filters'),
      ),
  ];

  Widget _stat(String label, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 8),
          Text(
            'Rs ${_currency.format(value)}',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _table() {
    if (entries.isEmpty) {
      return const Center(child: Text('No cash entries'));
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: ListView.separated(
        itemCount: entries.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final e = entries[i];
          final isIn = e['type'] == 'in';

          return ListTile(
            leading: Icon(
              isIn ? Icons.call_received : Icons.call_made,
              color: isIn ? Colors.green : Colors.red,
            ),
            title: Text(
              'Rs ${_currency.format(e['amount'])}',
              style: const TextStyle(fontWeight: FontWeight.w600),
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
