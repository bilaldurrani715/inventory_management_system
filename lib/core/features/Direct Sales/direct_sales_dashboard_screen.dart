import 'package:flutter/material.dart';

import '../../../database/database_helper.dart';
import '../../widgets/sidebar.dart';
import '../../routes/app_routes.dart';
import 'direct_sale_form.dart';
import 'direct_sales_dao.dart';

/* ========================= CONSTANTS ========================= */

const double kTabletWidth = 900;

/* ========================= DASHBOARD ========================= */

class DirectSalesDashboardScreen extends StatefulWidget {
  const DirectSalesDashboardScreen({super.key});

  @override
  State<DirectSalesDashboardScreen> createState() =>
      _DirectSalesDashboardScreenState();
}

class _DirectSalesDashboardScreenState
    extends State<DirectSalesDashboardScreen> {
  late DirectSalesDao dao;

  Map<String, num> summary = {};
  List<Map<String, dynamic>> rows = [];

  DateTime? from;
  DateTime? to;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final db = await DatabaseHelper.instance.database;
    dao = DirectSalesDao(db);
    await _load();
  }

  Future<void> _load() async {
    summary = await dao.getSummary(from: from, to: to);
    rows = await dao.getList(from: from, to: to);
    if (mounted) setState(() {});
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.directSales),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.directSales),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _header(),
                      const SizedBox(height: 12),
                      _summaryCards(),
                      const SizedBox(height: 12),
                      _filters(),
                      const SizedBox(height: 12),
                      Expanded(child: _table()),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.add),
                          label: const Text('Add Direct Sale'),
                          onPressed: _openAddDialog,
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

  Widget _header() => const Align(
    alignment: Alignment.centerLeft,
    child: Text(
      'Direct Sales',
      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
    ),
  );

  /* ========================= SUMMARY ========================= */

  Widget _summaryCards() {
    return Row(
      children: [
        _card('Total Buy', summary['totalBuy']),
        _card('Total Sale', summary['totalSale']),
        _card(
          'Net Profit',
          summary['profit'],
          isProfit: true,
        ),
        _card(
          'Sales Count',
          summary['count'],
          isMoney: false, // 🔥 FIX
        ),
      ],
    );
  }


  Widget _card(
      String title,
      num? value, {
        bool isMoney = true,
        bool isProfit = false,
      }) {
    final v = value ?? 0;

    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(title),
              const SizedBox(height: 6),
              Text(
                isMoney ? 'Rs ${v.toStringAsFixed(0)}' : v.toString(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isProfit
                      ? (v >= 0 ? Colors.green : Colors.red)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  /* ========================= FILTERS ========================= */

  Widget _filters() {
    return Row(
      children: [
        TextButton(
          child: Text(from == null
              ? 'From Date'
              : from!.toIso8601String().split('T').first),
          onPressed: () async {
            from = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            await _load();
          },
        ),
        TextButton(
          child: Text(to == null
              ? 'To Date'
              : to!.toIso8601String().split('T').first),
          onPressed: () async {
            to = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            await _load();
          },
        ),
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            from = null;
            to = null;
            _load();
          },
        ),
      ],
    );
  }

  /* ========================= TABLE ========================= */

  Widget _table() {
    if (rows.isEmpty) {
      return const Center(child: Text('No direct sales found'));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Supplier')),
          DataColumn(label: Text('Customer')),
          DataColumn(label: Text('Product')),
          DataColumn(label: Text('Qty')),
          DataColumn(label: Text('Buy Price')),
          DataColumn(label: Text('Sale Price')),
          DataColumn(label: Text('Profit')),
          DataColumn(label: Text('Date')),
        ],
        rows: rows.map((r) {
          return DataRow(
            cells: [
              DataCell(Text(r['supplier'] ?? '')),
              DataCell(Text(r['customer'] ?? '')),
              DataCell(Text(r['product'] ?? '')),
              DataCell(Text('${r['quantity']}')),

              // 🔥 NEW
              DataCell(Text('Rs ${r['total_buy']}')),
              DataCell(Text('Rs ${r['total_sale']}')),

              DataCell(
                Text(
                  'Rs ${r['profit']}',
                  style: TextStyle(
                    color: (r['profit'] as num) >= 0
                        ? Colors.green
                        : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DataCell(
                Text(
                  r['created_at'].toString().split('T').first,
                ),
              ),
            ],
          );
        }).toList(),

      ),
    );
  }

  /* ========================= ADD ========================= */

  Future<void> _openAddDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(
          width: 700,
          child: DirectSalesForm(),
        ),
      ),
    );

    if (saved == true) {
      await _load();
    }
  }
}
