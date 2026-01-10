import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/core/features/reports/reports_dao.dart';
import '../../routes/app_routes.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/page_header.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;
final NumberFormat _currency =
NumberFormat.decimalPattern('en_PK');

/* ========================= CASH FLOW REPORT ========================= */

class CashFlowReportScreen extends StatefulWidget {
  const CashFlowReportScreen({super.key});

  @override
  State<CashFlowReportScreen> createState() =>
      _CashFlowReportScreenState();
}

class _CashFlowReportScreenState extends State<CashFlowReportScreen> {
  double cashIn = 0;
  double cashOut = 0;
  double balance = 0;
  bool loading = true;

  DateTimeRange? range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /* ========================= DATA ========================= */

  Future<void> _load() async {
    setState(() => loading = true);

    final data = await ReportDao.cashFlow(
      from: range?.start,
      to: range?.end,
    );

    if (!mounted) return;
    setState(() {
      cashIn = data['in']!;
      cashOut = data['out']!;
      balance = data['balance']!;
      loading = false;
    });
  }

  /* ========================= DATE ========================= */

  Future<void> _pickRange() async {
    final now = DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      initialEntryMode: DatePickerEntryMode.calendar,
      firstDate: DateTime(2010),
      lastDate: DateTime(now.year + 1),
      initialDateRange: range ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
      helpText: 'Select period',
      confirmText: 'APPLY',
      cancelText: 'CANCEL',
    );

    if (picked != null) {
      setState(() => range = picked);
      _load();
    }
  }

  void _clearRange() {
    setState(() => range = null);
    _load();
  }

  String _rangeLabel() {
    if (range == null) return 'All Time';
    return '${_fmt(range!.start)} → ${_fmt(range!.end)}';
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
              : const Sidebar(activeRoute: AppRoutes.reports),

          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.reports),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageHeader(
                        title: 'Cash Flow',
                        subtitle: _rangeLabel(),
                      ),
                      const SizedBox(height: 16),

                      /// FILTERS (RESPONSIVE)
                      LayoutBuilder(
                        builder: (_, c) {
                          final isSmall = c.maxWidth < 600;
                          final widgets = _filterWidgets();

                          return isSmall
                              ? Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: widgets,
                          )
                              : Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: widgets,
                          );
                        },
                      ),

                      const SizedBox(height: 24),

                      /// STATS (RESPONSIVE)
                      LayoutBuilder(
                        builder: (_, c) {
                          final isSmall = c.maxWidth < 600;

                          if (isSmall) {
                            return Column(
                              children: [
                                _stat('Cash In', cashIn, Colors.green),
                                const SizedBox(height: 12),
                                _stat('Cash Out', cashOut, Colors.red),
                                const SizedBox(height: 12),
                                _stat(
                                  'Net Flow',
                                  balance,
                                  balance >= 0
                                      ? Colors.blue
                                      : Colors.orange,
                                ),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: _stat(
                                    'Cash In', cashIn, Colors.green),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _stat(
                                    'Cash Out', cashOut, Colors.red),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _stat(
                                  'Net Flow',
                                  balance,
                                  balance >= 0
                                      ? Colors.blue
                                      : Colors.orange,
                                ),
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 32),

                      /// PIE CHART (AUTO SCALE)
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1.2,
                            child: PieChart(
                              PieChartData(
                                sectionsSpace: 4,
                                centerSpaceRadius: 60,
                                sections: [
                                  PieChartSectionData(
                                    value: cashIn == 0 ? 1 : cashIn,
                                    title:
                                    'In\nRs ${_currency.format(cashIn)}',
                                    color: Colors.green,
                                    radius: 90,
                                    titleStyle: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  PieChartSectionData(
                                    value: cashOut == 0 ? 1 : cashOut,
                                    title:
                                    'Out\nRs ${_currency.format(cashOut)}',
                                    color: Colors.red,
                                    radius: 80,
                                    titleStyle: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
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
    OutlinedButton.icon(
      icon: const Icon(Icons.date_range),
      label: Text(_rangeLabel()),
      onPressed: _pickRange,
    ),
    if (range != null)
      TextButton(
        onPressed: _clearRange,
        child: const Text('Clear'),
      ),
  ];

  Widget _stat(String label, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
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
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
