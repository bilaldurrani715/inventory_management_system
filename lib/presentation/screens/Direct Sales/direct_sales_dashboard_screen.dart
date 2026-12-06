import 'package:flutter/material.dart';

import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/screens/Direct Sales/direct_sale_form.dart';
import 'package:inventory_management_system/data/daos/direct_sales_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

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
    CloudSyncService().syncFinishedTrigger.addListener(_load);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_load);
    _customerSearchCtrl.dispose();
    super.dispose();
  }


  Future<void> _init() async {
    final db = await DatabaseHelper.instance.database;
    dao = DirectSalesDao(db);
    await _load();
  }

  Future<void> _load() async {
    final businessId = await UserDao.getActiveBusinessId();

    summary = await dao.getSummary(
      businessId: businessId,
      from: from,
      to: to,
      customer: customerSearch,
    );

    rows = await dao.getList(
      businessId: businessId,
      from: from,
      to: to,
      customer: customerSearch,
    );

    if (mounted) setState(() {});
  }

  /* ========================= PIN CONFIRM ========================= */

  Future<bool> _confirmActionWithPin({required String actionLabel}) async {
    final loc = AppLocalizations.of(context);
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text('${loc?.confirm ?? "Confirm"} $actionLabel'),
        content: AppTextField(
          controller: pinCtrl,
          label: loc?.enterPin ?? 'Enter PIN',
          obscureText: true,
          keyboardType: TextInputType.number,
        ),
        actions: [
          AppButton(
            text: loc?.cancel ?? 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            text: actionLabel,
            onPressed: () async {
              final valid = await UserDao.login(pinCtrl.text.trim());
              if (!mounted) return;
              Navigator.pop(context, valid);
            },
          ),
        ],
      ),
    );

    pinCtrl.dispose();

    return ok ?? false;
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final loc = AppLocalizations.of(context);
        final width = constraints.maxWidth;
        final showSidebar = width >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    loc?.directSales ?? 'Direct Sales',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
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
                      if (showSidebar) ...[
                        _header(),
                        const SizedBox(height: 12),
                      ],
                      _summaryCards(isMobile: width < 600),
                      const SizedBox(height: 12),
                      _filters(isMobile: width < 600),
                      const SizedBox(height: 12),
                      Expanded(child: _listOrTable(isMobile: width < 600)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: const Color(0xFF1152D4),
            onPressed: _openAddDialog,
            child: const Icon(Icons.add, color: Colors.white),
          ),
        );
      },
    );
  }

  Widget _header() {
    final loc = AppLocalizations.of(context);
    return Align(
    alignment: Alignment.centerLeft,
    child: Text(
      loc?.directSales ?? 'Direct Sales',
      style: Theme.of(
        context,
      ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
  }

  /* ========================= SUMMARY ========================= */

  Widget _summaryCards({required bool isMobile}) {
    final loc = AppLocalizations.of(context);
    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              _card(loc?.totalBuy ?? 'Total Buy', summary['totalBuy']),
              const SizedBox(width: 8),
              _card(loc?.totalSale ?? 'Total Sale', summary['totalSale']),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _card(loc?.netProfit ?? 'Net Profit', summary['profit'], isProfit: true),
              const SizedBox(width: 8),
              _card(loc?.count ?? 'Count', summary['count'], isMoney: false),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        _card(loc?.totalBuy ?? 'Total Buy', summary['totalBuy']),
        const SizedBox(width: 8),
        _card(loc?.totalSale ?? 'Total Sale', summary['totalSale']),
        const SizedBox(width: 8),
        _card(loc?.netProfit ?? 'Net Profit', summary['profit'], isProfit: true),
        const SizedBox(width: 8),
        _card(loc?.salesCount ?? 'Sales Count', summary['count'], isMoney: false),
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
              style: Theme.of(
                context,
              ).textTheme.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              isMoney ? 'Rs ${CurrencyFormatter.format(v)}' : v.toString(),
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

  Widget _filters({required bool isMobile}) {
    final loc = AppLocalizations.of(context);
    if (isMobile) {
      return Column(
        children: [
          AppTextField(
            controller: _customerSearchCtrl,
            label: loc?.searchCustomer ?? 'Search Customer',
            prefixIcon: const Icon(Icons.search),
            onChanged: (v) async {
              customerSearch = v.trim().isEmpty ? null : v.trim();
              await _load();
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: from == null
                      ? (loc?.from ?? 'From')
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
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  text: to == null
                      ? (loc?.to ?? 'To')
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
              ),
              IconButton(
                onPressed: () {
                  from = null;
                  to = null;
                  customerSearch = null;
                  _customerSearchCtrl.clear();
                  _load();
                },
                icon: const Icon(Icons.clear),
              ),
            ],
          ),
        ],
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        SizedBox(
          width: 250,
          child: AppTextField(
            controller: _customerSearchCtrl,
            label: loc?.searchCustomer ?? 'Search Customer',
            prefixIcon: const Icon(Icons.search),
            onChanged: (v) async {
              customerSearch = v.trim().isEmpty ? null : v.trim();
              await _load();
            },
          ),
        ),
        AppButton(
          text: from == null
              ? (loc?.fromDate ?? 'From Date')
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
          text: to == null ? (loc?.toDate ?? 'To Date') : to!.toIso8601String().split('T').first,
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
          text: loc?.clear ?? 'Clear',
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

  /* ========================= LIST OR TABLE ========================= */

  Widget _listOrTable({required bool isMobile}) {
    final loc = AppLocalizations.of(context);
    if (rows.isEmpty) {
      return Center(child: Text(loc?.noDirectSalesFound ?? 'No direct sales found'));
    }

    if (isMobile) {
      return ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final r = rows[index];
          return AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        r['customer'] ?? (loc?.directCustomer ?? 'Direct Customer'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      r['created_at'].toString().split('T').first,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${loc?.product ?? "Product"}: ${r['product'] ?? '-'}',
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (r['payment_type']?.toString().toLowerCase() == 'bank' ? Colors.indigo : Colors.green).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        (r['payment_type']?.toString().toLowerCase() == 'bank')
                            ? (r['bank_name'] != null && r['bank_name'].toString().isNotEmpty ? '${loc?.bank ?? "Bank"}: ${r['bank_name']}' : (loc?.bank ?? 'BANK'))
                            : (loc?.cash ?? 'CASH'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: r['payment_type']?.toString().toLowerCase() == 'bank' ? Colors.indigo : Colors.green.shade800,
                        ),
                      ),
                    ),
                    if (r['note'] != null && r['note'].toString().trim().isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Note: ${r['note']}',
                          style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.blueGrey.shade700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${loc?.qty ?? "Qty"}: ${r['quantity']}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${loc?.profit ?? "Profit"}: Rs ${r['profit']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: (r['profit'] as num) >= 0
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.edit,
                            color: Colors.blue,
                            size: 20,
                          ),
                          onPressed: () => _handleEdit(r),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete,
                            color: Colors.red,
                            size: 20,
                          ),
                          onPressed: () => _handleDelete(r),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: AppPaginatedTable<Map<String, dynamic>>(
        columnSpacing: 32,
        items: rows,
        columns: [
          DataColumn(
            label: Text(
              '#',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          DataColumn(label: Text(loc?.supplier ?? 'Supplier')),
          DataColumn(label: Text(loc?.customer ?? 'Customer')),
          DataColumn(label: Text(loc?.product ?? 'Product')),
          DataColumn(label: Text(loc?.qty ?? 'Qty')),
          DataColumn(label: Text(loc?.buyPrice ?? 'Buy Price')),
          DataColumn(label: Text(loc?.salePrice ?? 'Sale Price')),
          DataColumn(label: Text(loc?.profit ?? 'Profit')),
          DataColumn(label: Text(loc?.mode ?? 'Mode')),
          DataColumn(label: Text(loc?.date ?? 'Date')),
          DataColumn(label: Text(loc?.actions ?? 'Actions')),
        ],
        buildIndexedRow: (index, r) {
          return DataRow(
            cells: [
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ),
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (r['payment_type']?.toString().toLowerCase() == 'bank' ? Colors.indigo : Colors.green).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        (r['payment_type']?.toString().toLowerCase() == 'bank')
                            ? (r['bank_name'] != null && r['bank_name'].toString().isNotEmpty ? '${loc?.bank ?? "Bank"}: ${r['bank_name']}' : (loc?.bank ?? 'BANK'))
                            : (loc?.cash ?? 'CASH'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: r['payment_type']?.toString().toLowerCase() == 'bank' ? Colors.indigo : Colors.green.shade800,
                        ),
                      ),
                    ),
                    if (r['note'] != null && r['note'].toString().trim().isNotEmpty)
                      Text(
                        r['note'].toString(),
                        style: TextStyle(fontSize: 10, color: Colors.blueGrey.shade600, fontStyle: FontStyle.italic),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              DataCell(Text(r['created_at'].toString().split('T').first)),
              DataCell(
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () => _handleEdit(r),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _handleDelete(r),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleEdit(Map<String, dynamic> r) async {
    final loc = AppLocalizations.of(context);
    final allowed = await _confirmActionWithPin(actionLabel: loc?.update ?? 'Update');
    if (!allowed) return;

    if (!mounted) return;
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(width: 700, child: DirectSalesForm(sale: r)),
      ),
    );

    if (updated == true) {
      await _load();
    }
  }

  Future<void> _handleDelete(Map<String, dynamic> r) async {
    final loc = AppLocalizations.of(context);
    final allowed = await _confirmActionWithPin(actionLabel: loc?.delete ?? 'Delete');
    if (!allowed) return;

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(loc?.deleteDirectSale ?? 'Delete Direct Sale'),
        content: Text(loc?.deleteDirectSaleConfirm ?? 'Are you sure you want to delete this record?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(loc?.delete ?? 'Delete'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await dao.delete(r['id']);
      await _load();
    }
  }

  /* ========================= ADD ========================= */

  Future<void> _openAddDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          Dialog(child: SizedBox(width: 700, child: DirectSalesForm())),
    );

    if (saved == true) {
      await _load();
    }
  }
}
