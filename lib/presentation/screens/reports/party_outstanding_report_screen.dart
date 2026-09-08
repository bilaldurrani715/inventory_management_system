import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';

import 'package:inventory_management_system/data/daos/reports_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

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
    CloudSyncService().syncFinishedTrigger.addListener(_load);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_load);
    super.dispose();
  }


  /* ===================== DATA ===================== */

  Future<void> _load() async {
    setState(() => loading = true);

    final businessId = await UserDao.getActiveBusinessId();
    final summary = await ReportDao.partyOutstanding(
      businessId: businessId,
      from: range?.start,
      to: range?.end,
    );

    rows = await ReportDao.partyOutstandingTable(
      businessId: businessId,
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
      initialDateRange:
          range ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= 900;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    AppLocalizations.of(context)?.partyOutstanding ?? 'Party Outstanding',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.reports),

          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.reports),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 12 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            /// HEADER + FILTER
                            if (showSidebar)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  PageHeader(
                                    onBack: () => Navigator.pop(context),
                                    title: AppLocalizations.of(context)?.partyOutstanding ?? 'Party Outstanding',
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
                                          child: Text(AppLocalizations.of(context)?.clearBtn ?? 'Clear'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              )
                            else ...[
                              Text(
                                _rangeLabel(),
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.date_range,
                                      size: 16,
                                    ),
                                    label: Text(AppLocalizations.of(context)?.period ?? 'Period'),
                                    onPressed: _pickRange,
                                  ),
                                  if (range != null)
                                    TextButton(
                                      onPressed: _clearRange,
                                      child: Text(AppLocalizations.of(context)?.clearBtn ?? 'Clear'),
                                    ),
                                ],
                              ),
                            ],

                            const SizedBox(height: 24),

                            /// SUMMARY CARDS
                            if (width < 600)
                              Column(
                                children: [
                                  _stat('Receivable', receivable, Colors.green),
                                  const SizedBox(height: 12),
                                  _stat('Payable', payable, Colors.red),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: _stat(
                                      'Receivable',
                                      receivable,
                                      Colors.green,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: _stat(
                                      'Payable',
                                      payable,
                                      Colors.red,
                                    ),
                                  ),
                                ],
                              ),

                            const SizedBox(height: 24),

                            /// MAIN TABLE / LIST
                            Expanded(child: _partyTable(width < 600)),

                            const SizedBox(height: 24),

                            /// PIE CHART
                            if (width >= 600)
                              SizedBox(height: 280, child: _pieChart()),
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

  /* ===================== WIDGETS ===================== */

  Widget _partyTable(bool isMobile) {
    if (rows.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context)?.noOutstandingParties ?? 'No outstanding parties'));
    }

    if (isMobile) {
      return ListView.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final r = rows[i];
          final total = (r['total_business'] as num).toDouble();
          final cash = (r['total_cash'] as num).toDouble();
          final outstanding = total - cash;
          final isCustomer = r['type'] == 'customer';

          return AppCard(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                r['name'],
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(isCustomer ? 'Customer' : 'Supplier'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Rs ${CurrencyFormatter.format(outstanding)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isCustomer ? Colors.green : Colors.red,
                    ),
                  ),
                  Text(
                    'Bill: Rs ${CurrencyFormatter.format(total)}',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Color(0xFFE5E7EB)),
      ),
      child: AppPaginatedTable<Map<String, dynamic>>(
        columnSpacing: 28,
        items: rows,
        columns: [
          DataColumn(label: Text(AppLocalizations.of(context)?.partyAlt ?? 'PARTY')),
          DataColumn(label: Text(AppLocalizations.of(context)?.type ?? 'TYPE')),
          DataColumn(label: Text(AppLocalizations.of(context)?.totalUpper ?? 'TOTAL')),
          DataColumn(label: Text(AppLocalizations.of(context)?.cashAlt ?? 'CASH')),
          DataColumn(label: Text(AppLocalizations.of(context)?.outstanding ?? 'OUTSTANDING')),
        ],
        buildRow: (r) {
          final total = (r['total_business'] as num).toDouble();
          final cash = (r['total_cash'] as num).toDouble();
          final outstanding = total - cash;
          final isCustomer = r['type'] == 'customer';

          return DataRow(
            cells: [
              DataCell(Text(r['name'])),
              DataCell(Text(isCustomer ? 'Customer' : 'Supplier')),
              DataCell(Text('Rs ${CurrencyFormatter.format(total)}')),
              DataCell(Text('Rs ${CurrencyFormatter.format(cash)}')),
              DataCell(
                Text(
                  'Rs ${CurrencyFormatter.format(outstanding)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isCustomer ? Colors.green : Colors.red,
                  ),
                ),
              ),
            ],
          );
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
            title: 'Receivable\nRs ${CurrencyFormatter.format(receivable)}',
            color: Colors.green,
            radius: 90,
            titleStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          PieChartSectionData(
            value: payable == 0 ? 1 : payable,
            title: 'Payable\nRs ${CurrencyFormatter.format(payable)}',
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
            'Rs ${CurrencyFormatter.format(value)}',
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
