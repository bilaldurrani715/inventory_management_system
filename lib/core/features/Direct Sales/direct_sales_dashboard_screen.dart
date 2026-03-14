import 'package:flutter/material.dart';

import '../../../database/database_helper.dart';
import '../../../database/user_dao.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_textfield.dart';
import '../../widgets/dialogs/app_confirm_dialog.dart';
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
  final TextEditingController _customerSearchCtrl = TextEditingController();
  String? customerSearch;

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
    summary = await dao.getSummary(
      from: from,
      to: to,
      customer: customerSearch,
    );

    rows = await dao.getList(
      from: from,
      to: to,
      customer: customerSearch,
    );

    if (mounted) setState(() {});
  }

  /* ========================= PIN CONFIRM ========================= */

  Future<bool> _confirmActionWithPin({
    required String actionLabel,
  }) async {
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text('Confirm $actionLabel'),
        content: AppTextField(
          controller: pinCtrl,
          label: 'Enter PIN',
          obscureText: true,
          keyboardType: TextInputType.number,
        ),
        actions: [
          AppButton(
            text: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            text: actionLabel,
            onPressed: () async {
              final valid = await UserDao.login(pinCtrl.text.trim());
              Navigator.pop(context, valid);
            },
          ),
        ],
      ),
    );

    return ok ?? false;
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
                        child: AppButton(
                          text: 'Add Direct Sale',
                          icon: Icons.add,
                          onPressed: _openAddDialog,
                        )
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

  Widget _header() => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      'Direct Sales',
        style: Theme.of(context).textTheme.headlineMedium!
    ),
  );

  /* ========================= SUMMARY ========================= */

  Widget _summaryCards() {
    return Row(
      children: [
        _card('Total Buy', summary['totalBuy']),
        _card('Total Sale', summary['totalSale']),
        _card('Net Profit', summary['profit'], isProfit: true),
        _card('Sales Count', summary['count'], isMoney: false),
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
    final scheme = Theme.of(context).colorScheme;

    Color? valueColor;

    if (isProfit) {
      valueColor = v >= 0 ? scheme.primary : scheme.error;
    }

    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium!
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              isMoney ? 'Rs ${v.toStringAsFixed(0)}' : v.toString(),
              style: Theme.of(context).textTheme.titleLarge!.copyWith(
                fontWeight: FontWeight.bold,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /* ========================= FILTERS ========================= */

  Widget _filters() {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [

        SizedBox(
          width: 250,
          child: AppTextField(
            controller: _customerSearchCtrl,
            label: 'Search Customer',
            prefixIcon: const Icon(Icons.search),
            onChanged: (v) async {
              customerSearch = v.trim().isEmpty ? null : v.trim();
              await _load();
            },
          ),
        ),

        AppButton(
          text: from == null
              ? 'From Date'
              : from!.toIso8601String().split('T').first,
          variant: AppButtonVariant.outline,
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

        AppButton(
          text: to == null
              ? 'To Date'
              : to!.toIso8601String().split('T').first,
          variant: AppButtonVariant.outline,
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

        AppButton(
          text: 'Clear',
          icon: Icons.clear,
          variant: AppButtonVariant.text,
          onPressed: () {
            from = null;
            to = null;
            customerSearch = null;
            _customerSearchCtrl.clear();
            _load();
          },
        ),
      ],
    );
  }

  /* ========================= TABLE ========================= */

  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  Widget _table() {
    if (rows.isEmpty) {
      return const Center(child: Text('No direct sales found'));
    }

    return Scrollbar(
      controller: _verticalController,
      thumbVisibility: true,
      interactive: true,
      child: SingleChildScrollView(
        controller: _verticalController,
        child: Scrollbar(
          controller: _horizontalController,
          thumbVisibility: true,
          interactive: true,
          notificationPredicate: (notification) =>
          notification.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 1200),
              child: DataTable(
                columnSpacing: 32,
                columns: const [
                  DataColumn(label: Text('Supplier')),
                  DataColumn(label: Text('Customer')),
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Qty')),
                  DataColumn(label: Text('Buy Price')),
                  DataColumn(label: Text('Sale Price')),
                  DataColumn(label: Text('Profit')),
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: rows.map((r) {
                  return DataRow(
                    cells: [
                      DataCell(Text(r['supplier'] ?? '')),
                      DataCell(Text(r['customer'] ?? '')),
                      DataCell(Text(r['product'] ?? '')),
                      DataCell(Text('${r['quantity']}')),
                      DataCell(Text('Rs ${r['total_buy']}')),
                      DataCell(Text('Rs ${r['total_sale']}')),
                      DataCell(
                        Text(
                          'Rs ${r['profit']}',
                          style: TextStyle(
                            color: (r['profit'] as num) >= 0
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          r['created_at'].toString().split('T').first,
                        ),
                      ),
                      DataCell(
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () async {
                                final allowed =
                                await _confirmActionWithPin(
                                  actionLabel: 'Update',
                                );
                                if (!allowed) return;

                                final updated = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => Dialog(
                                    child: SizedBox(
                                      width: 700,
                                      child: DirectSalesForm(sale: r),
                                    ),
                                  ),
                                );

                                if (updated == true) {
                                  await _load();
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                final allowed =
                                await _confirmActionWithPin(
                                  actionLabel: 'Delete',
                                );
                                if (!allowed) return;

                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Delete Direct Sale'),
                                    content: const Text(
                                        'Are you sure you want to delete this record?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );

                                if (ok == true) {
                                  await dao.delete(r['id']);
                                  await _load();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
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
