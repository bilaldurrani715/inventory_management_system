import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_confirm_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_pin_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:intl/intl.dart';

class PartyLedgerScreen extends StatefulWidget {
  const PartyLedgerScreen({super.key});

  @override
  State<PartyLedgerScreen> createState() => _PartyLedgerScreenState();
}

class _PartyLedgerScreenState extends State<PartyLedgerScreen> {
  Map<String, dynamic>? party;
  bool loading = true;
  int? _expandedProductId;

  double totalBusiness = 0;
  double totalCash = 0;
  double balance = 0;

  int totalCustomers = 0;
  int totalSuppliers = 0;
  late final isCustomer = party!['type'] == 'customer';

  List<Map<String, dynamic>> cashRows = [];
  List<Map<String, dynamic>> productRows = [];
  final Map<int, List<Map<String, dynamic>>> _batchCache = {};

  /// 🔥 NEW: stock summary per product
  List<Map<String, dynamic>> productStockSummary = [];

  String formatDateTime(String isoString) {
    final dateTime = DateTime.parse(isoString);

    final date = DateFormat('dd MMM yyyy').format(dateTime);
    final time = DateFormat('hh:mm a').format(dateTime);

    return '$date  |  $time';
  }
  
  Future<void> _deleteAllCashEntries() async {
    final confirm = await AppConfirmDialog.danger(
      context,
      title: 'Delete ALL Cash Entries',
      message:
      'This will permanently delete ALL cash entries.\n\n'
          'This action CANNOT be undone.\n\n'
          'Are you sure?',
    );

    if (!confirm) return;

    await PartyDao.deleteAllCashForParty(party!['id']);

    loading = true;
    await _load();
  }

  Future<void> _deleteSingleCashEntry(int transactionId) async {
    final confirm = await AppConfirmDialog.danger(
      context,
      title: 'Delete Cash Entry',
      message:
      'This will delete this entry.\n'
          'This action cannot be undone.',
    );

    if (!confirm) return;

    await PartyDao.deleteCashEntryByTransaction(transactionId);

    loading = true;
    await _load();
  }

  Future<void> _showEditPartyDialog() async {
    final formKey = GlobalKey<FormState>();

    final nameCtrl = TextEditingController(text: party!['name']);
    final phoneCtrl = TextEditingController(text: party!['phone'] ?? '');

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          'Edit ${party!['type'] == 'customer' ? 'Customer' : 'Supplier'}',
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              /// NAME
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

              /// PHONE
              TextFormField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  hintText: 'e.g. 03000000000',
                ),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return null; // ✅ optional
                  }

                  final value = v.trim();

                  // digits with optional +
                  final phoneRegex = RegExp(r'^\+?\d{10,15}$');

                  if (!phoneRegex.hasMatch(value)) {
                    return 'Enter a valid phone number';
                  }

                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            child: const Text('Save'),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              await PartyDao.updateParty(
                partyId: party!['id'],
                name: nameCtrl.text.trim(),
                contact: phoneCtrl.text.trim().isEmpty
                    ? null
                    : phoneCtrl.text.trim(),
              );

              // 🔥 RELOAD PARTY ITSELF
              final freshParty = await PartyDao.getById(party!['id']);
              if (freshParty != null) {
                party = freshParty;
              }

              Navigator.pop(context);

              // 🔄 Reload ledger
              loading = true;
              _batchCache.clear();
              await _load();
            },
          ),
        ],
      ),
    );
  }





  Future<void> _deleteTransaction(int transactionId) async {
    final ok = await AppPinDialog.confirm(context);
    if (!ok) return;

    try {
      await TransactionService.deleteTransaction(transactionId);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaction deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );

      setState(() => loading = true);
      await _load();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (party != null) return; // prevent double load

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args == null) {
      loading = false;
      return;
    }

    final arg = args as Map<String, dynamic>;

    PartyDao.getById(arg['id']).then((freshParty) {
      if (!mounted || freshParty == null) return;

      party = freshParty;
      _load();
    });
  }

  Future<void> _load() async {
    _batchCache.clear(); // 🧹 WIPE OLD DATA CACHE
    final data = await PartyDao.ledgerDetailed(party!['id']);
    final summary = await PartyDao.partySummaryByItems(party!['id']);

    /// 🔥 NEW DATA LOAD (no impact on existing logic)
    productStockSummary = await PartyDao.partyProductStockSummary(party!['id']);

    totalCustomers = await PartyDao.totalCustomers();
    totalSuppliers = await PartyDao.totalSuppliers();

    if (!mounted) return;
    setState(() {
      productRows = data['products']!;
      cashRows = data['cash']!;
      totalBusiness = summary['total']!;
      totalCash = summary['cash']!;
      balance = summary['balance']!;
      loading = false;
    });
  }

  Future<List<Map<String, dynamic>>> _loadBatches(
    int supplierId,
    int productId,
  ) async {
    if (_batchCache.containsKey(productId)) {
      return _batchCache[productId]!;
    }

    final rows = await PartyDao.supplierBatchStock(supplierId, productId);

    _batchCache[productId] = rows;
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Row(
        children: [
          const Sidebar(activeRoute: AppRoutes.partyLedger),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: DefaultTabController(
                length: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _summaryHeader(isCustomer),
                    const SizedBox(height: 24),

                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: const TabBar(
                        labelColor: Colors.black,
                        unselectedLabelColor: Colors.black54,
                        indicatorColor: Colors.blue,
                        tabs: [
                          Tab(text: 'Cash Ledger'),
                          Tab(text: 'Product Ledger'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    Expanded(
                      child: TabBarView(
                        children: [
                          _cashTable(),
                          _productTable(), // 🔥 updated
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// =========================
  /// SUMMARY HEADER (UNCHANGED)
  /// =========================
  Widget _summaryHeader(bool isCustomer) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          /// LEFT SIDE (UNCHANGED)
          Row(
            children: [

              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: ()=>Navigator.pop(context),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    party!['name'],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isCustomer ? 'Customer' : 'Supplier',
                    style: const TextStyle(color: Colors.black54),
                  ),
                  Text(
                    'Contact: ${party!['phone'] ?? '-'}',
                    style: const TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Customers: $totalCustomers   |   Suppliers: $totalSuppliers',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),

          /// RIGHT SIDE (EDIT BUTTON + TOTALS)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              /// 🔥 EDIT BUTTON (ONLY PARTY)
              IconButton(
                tooltip: 'Edit ${isCustomer ? 'Customer' : 'Supplier'}',
                icon: const Icon(Icons.edit, size: 20),
                onPressed: _showEditPartyDialog,
              ),

              Text(
                isCustomer
                    ? 'Total Sales: Rs ${totalBusiness.toStringAsFixed(0)}'
                    : 'Total Purchases: Rs ${totalBusiness.toStringAsFixed(0)}',
              ),
              Text(
                isCustomer
                    ? 'Received: Rs ${totalCash.toStringAsFixed(0)}'
                    : 'Paid: Rs ${totalCash.toStringAsFixed(0)}',
              ),
              const SizedBox(height: 6),
              Text(
                'Balance: Rs ${balance.abs().toStringAsFixed(0)}',
                style: TextStyle(
                  color: balance == 0
                      ? AppColors.textLight
                      : isCustomer
                      ? AppColors.success
                      : Theme.of(context).colorScheme.error,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// =========================
  /// CASH TABLE (UNCHANGED)
  /// =========================
  Widget _cashTable() {
    if (cashRows.isEmpty) {
      return const Center(child: Text('No cash entries'));
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔥 DELETE ALL BUTTON
          TextButton.icon(
            icon: const Icon(Icons.delete_forever, color: Colors.red),
            label: const Text(
              'Delete All Cash Entries',
              style: TextStyle(color: Colors.red),
            ),
            onPressed: _deleteAllCashEntries,
          ),
      
          const SizedBox(height: 8),
          _ledgerTableContainer(
            context,
            child: AppPaginatedTable<Map<String, dynamic>>(
              columnSpacing: 24,
              items: cashRows,
              columns: const [
                DataColumn(label: Text('DATE')),
                DataColumn(label: Text('MODE')),
                DataColumn(label: Text('BILL')),
                DataColumn(label: Text('DETAIL')),
                DataColumn(label: Text('AMOUNT')),
                DataColumn(label: Text('ACTION')), // 🔥 NEW
              ],
              buildRow: (r) {

                final int transactionId = (r['id'] as int?) ?? 0;
                final double amount =
                    (r['cash_amount'] as num?)?.toDouble() ?? 0;

                final bool isIn =
                    (r['cash_type']?.toString() ?? '') == 'in';

                final String paymentType =
                (r['payment_type']?.toString() ?? 'cash');

                final bool isSettlement =
                    ((r['total'] as num?)?.toDouble() ?? 0) == 0;

                String detail;

                if (paymentType == 'cash') {
                  detail = 'Cash';
                } else {
                  final parts = <String>[];

                  if (r['bank_name'] != null) {
                    parts.add(r['bank_name'].toString());
                  }

                  if (r['account'] != null) {
                    parts.add('Acc: ${r['account']}');
                  }

                  if (r['transaction_ref'] != null) {
                    parts.add('Ref: ${r['transaction_ref']}');
                  }

                  detail = parts.isEmpty ? 'Bank' : parts.join(' | ');
                }

                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        (r['payment_date'] ?? r['created_at'])
                            ?.toString()
                            .split('T')
                            .first ??
                            '',
                      ),
                    ),
                    DataCell(Text(paymentType.toUpperCase())),
                    DataCell(Text((r['bill_no'] ?? '-').toString())),
                    DataCell(Text(detail)),
                    DataCell(
                      Text(
                        'Rs ${amount.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: isIn ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    DataCell(
                      isSettlement && transactionId != 0
                          ? IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        tooltip: 'Delete entry',
                        onPressed: () async {
                          final ok = await AppPinDialog.confirm(context);
                          if (!ok) return;

                          await _deleteSingleCashEntry(transactionId);
                        },
                      )
                          : const Text('-', style: TextStyle(color: Colors.grey)),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// =========================
  /// PRODUCT TABLE (UPDATED)
  /// =========================
  Widget _productTable() {
    if (isCustomer) {
      return _customerProductTable();
    }

    if (productStockSummary.isEmpty) {
      return const Center(child: Text('No product data'));
    }

    return ListView.builder(
      itemCount: productStockSummary.length,
      itemBuilder: (context, index) {
        final r = productStockSummary[index];

        final productId = r['product_id'] as int;
        final purchased = (r['total_purchased'] as num?)?.toDouble() ?? 0;
        final sold = (r['total_sold'] as num?)?.toDouble() ?? 0;
        final remaining = (r['remaining_stock'] as num?)?.toDouble() ?? 0;


        return AppCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            initiallyExpanded: _expandedProductId == productId,
            onExpansionChanged: (expanded) {
              setState(() {
                _expandedProductId = expanded ? productId : null;
              });
            },
            title: Text(
              r['product_name'],
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Row(
              children: [
                _qtyChip('Purchased', purchased, AppColors.primary),
                _qtyChip('Sold', sold, Theme.of(context).colorScheme.error),
                _qtyChip('Remaining', remaining, AppColors.success),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _loadBatches(party!['id'], productId),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }

                    final batches = snapshot.data!;
                    if (batches.isEmpty) {
                      return const Text('No batch data');
                    }

                    return Column(
                      children: batches.map((b) {
                        final int transactionId =
                            b['source_transaction_id'] as int;
                        final double purchased =
                            (b['purchased'] as num?)?.toDouble() ?? 0;
                        final double sold =
                            (b['sold'] as num?)?.toDouble() ?? 0;
                        final double remaining =
                            (b['remaining'] as num?)?.toDouble() ?? 0;
                        final double rate =
                            (b['purchase_rate'] as num?)?.toDouble() ?? 0;

                        String formatRate(double rate) {
                          return rate % 1 == 0
                              ? rate.toInt().toString()
                              : rate.toStringAsFixed(4);
                        }
                        return AppCard(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            title: Text(
                              'Container: ${b['container_no'] ?? '-'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Purchased: $purchased   '
                              'Sold: $sold   '
                              'Remaining: $remaining   '
                              'Rate: Rs ${formatRate(rate)}   '
                              'Purchased Date: ${formatDateTime(b['received_at'] as String)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                /// EDIT
                                IconButton(
                                  icon: const Icon(Icons.edit, size: 20),
                                  tooltip: 'Edit Purchase',
                                  onPressed: () async {
                                    await Navigator.pushNamed(
                                      context,
                                      AppRoutes.transactionEdit,
                                      arguments: transactionId,
                                    );

                                    setState(() => loading = true);
                                    await _load();
                                  },
                                ),

                                // /// DELETE
                                // IconButton(
                                //   icon: const Icon(
                                //     Icons.delete,
                                //     size: 20,
                                //     color: Colors.red,
                                //   ),
                                //   tooltip: 'Delete Purchase',
                                //   onPressed: () =>
                                //       _deleteTransaction(transactionId),
                                // ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _qtyChip(String label, double value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Chip(
        label: Text(
          '$label: ${value.toStringAsFixed(2)}',
          style: const TextStyle(fontSize: 12),
        ),
        backgroundColor: color.withOpacity(0.1),
        labelStyle: TextStyle(color: color),
      ),
    );
  }

  Widget _customerProductTable() {
    if (productRows.isEmpty) {
      return const Center(child: Text('No product data'));
    }

    return _ledgerTableContainer(
      context,
      child: AppPaginatedTable<Map<String, dynamic>>(
        columnSpacing: 24,
        items: productRows,
        columns: const [
          DataColumn(label: Text('PRODUCT')),
          DataColumn(label: Text('BILL')),
          DataColumn(label: Text('SOLD QTY')),
          DataColumn(label: Text('UNIT PRICE')),
          DataColumn(label: Text('TOTAL')),
          DataColumn(label: Text('ACTION')), // ✅ NEW
        ],
        buildRow: (r) {
          final int transactionId = r['transaction_id'];
          final int productId = r['product_id'];

          final qty = (r['quantity'] as num).toDouble();
          final price = (r['price'] as num).toDouble();
          final total = qty * price;

          return DataRow(
            cells: [
              DataCell(Text(r['product_name'])),

              DataCell(
                Text(
                  r['bill_no'] != null ? '${r['bill_no']}' : '-',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),

              DataCell(Text(qty.toStringAsFixed(2))),
              DataCell(Text('Rs ${price.toStringAsFixed(0)}')),

              DataCell(
                Text(
                  'Rs ${total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),

              /// ✅ ACTION COLUMN
              DataCell(
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, size: 20),
                      tooltip: 'Edit',
                      onPressed: () async {
                        await Navigator.pushNamed(
                          context,
                          AppRoutes.transactionEdit,
                          arguments: transactionId,
                        );

                        setState(() => loading = true);
                        await _load();
                      },
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete,
                        size: 20,
                        color: Colors.red,
                      ),
                      tooltip: 'Delete',
                      onPressed: () => _deleteTransaction(transactionId),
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

  Widget _ledgerTableContainer(BuildContext context, {required Widget child}) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: child,
    );
  }
}
