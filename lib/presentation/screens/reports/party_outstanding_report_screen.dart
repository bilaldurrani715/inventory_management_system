import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import 'package:inventory_management_system/data/daos/reports_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';

class PartyOutstandingReportScreen extends StatefulWidget {
  const PartyOutstandingReportScreen({super.key});

  @override
  State<PartyOutstandingReportScreen> createState() =>
      _PartyOutstandingReportScreenState();
}

class _PartyOutstandingReportScreenState
    extends State<PartyOutstandingReportScreen> {
  double receivable = 0;
  double payable = 0;
  bool loading = true;

  DateTimeRange? range;
  List<Map<String, dynamic>> rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /* ===================== DATA ===================== */

  Future<void> _load() async {
    setState(() => loading = true);

    final summary = await ReportDao.partyOutstanding(
      from: range?.start,
      to: range?.end,
    );

    rows = await ReportDao.partyOutstandingTable(
      from: range?.start,
      to: range?.end,
    );

    if (!mounted) return;
    setState(() {
      receivable = summary['receivable']!;
      payable = summary['payable']!;
      loading = false;
    });
  }

  /* ===================== DATE ===================== */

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

  /* ===================== UI ===================== */

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          const Sidebar(activeRoute: AppRoutes.reports),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// HEADER + FILTER (ONE LINE)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      PageHeader(
                        onBack: ()=> Navigator.pop(context),
                        title: 'Party Outstanding',
                        subtitle: _rangeLabel(),
                      ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.date_range),
                            label: Text(_rangeLabel()),
                            onPressed: _pickRange,
                          ),
                          if (range != null) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: _clearRange,
                              child: const Text('Clear'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  /// SUMMARY CARDS
                  Row(
                    children: [
                      Expanded(
                        child: _stat(
                            'Receivable', receivable, Colors.green),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child:
                        _stat('Payable', payable, Colors.red),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  /// MAIN TABLE (PRIMARY)
                  Expanded(child: _partyTable()),

                  const SizedBox(height: 24),

                  /// OPTIONAL CHART (SECONDARY)
                  SizedBox(
                    height: 280,
                    child: _pieChart(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /* ===================== WIDGETS ===================== */

  Widget _partyTable() {
    if (rows.isEmpty) {
      return const Center(child: Text('No outstanding parties'));
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: AppPaginatedTable<Map<String, dynamic>>(
        columnSpacing: 28,
        items: rows,
        columns: const [
          DataColumn(label: Text('PARTY')),
          DataColumn(label: Text('TYPE')),
          DataColumn(label: Text('TOTAL')),
          DataColumn(label: Text('CASH')),
          DataColumn(label: Text('OUTSTANDING')),
        ],
        buildRow: (r) {
          final total = (r['total_business'] as num).toDouble();
          final cash = (r['total_cash'] as num).toDouble();
          final outstanding = total - cash;
          final isCustomer = r['type'] == 'customer';

          return DataRow(cells: [
            DataCell(Text(r['name'])),
            DataCell(Text(isCustomer ? 'Customer' : 'Supplier')),
            DataCell(Text('Rs ${total.toStringAsFixed(0)}')),
            DataCell(Text('Rs ${cash.toStringAsFixed(0)}')),
            DataCell(
              Text(
                'Rs ${outstanding.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isCustomer ? Colors.green : Colors.red,
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _pieChart() {
    return PieChart(
      PieChartData(
        sectionsSpace: 4,
        centerSpaceRadius: 60,
        sections: [
          PieChartSectionData(
            value: receivable == 0 ? 1 : receivable,
            title: 'Receivable\nRs ${receivable.toStringAsFixed(0)}',
            color: Colors.green,
            radius: 90,
            titleStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          PieChartSectionData(
            value: payable == 0 ? 1 : payable,
            title: 'Payable\nRs ${payable.toStringAsFixed(0)}',
            color: Colors.red,
            radius: 80,
            titleStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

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
            'Rs ${value.toStringAsFixed(0)}',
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
