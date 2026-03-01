import 'package:flutter/material.dart';
import '../../../database/party_dao.dart';
import '../../database/user_dao.dart';
import '../routes/app_routes.dart';
import '../services/transaction_service.dart';
import '../widgets/sidebar.dart';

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

  Future<void> _deleteAllCashEntries() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete ALL Cash Entries'),
        content: const Text(
          'This will permanently delete ALL cash received/paid entries '
              'for this party.\n\n'
              'Bills and products will remain, but outstanding will reset.\n\n'
              'This action CANNOT be undone.\n\n'
              'Are you absolutely sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('DELETE ALL'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await PartyDao.deleteAllCashForParty(party!['id']);

    loading = true;
    await _load();
  }

  Future<void> _deleteSingleCashEntry(int transactionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Cash Entry'),
        content: const Text(
          'This will delete this cash entry only.\n'
              'This action cannot be undone.\n\n'
              'Do you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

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

  Future<bool> _confirmDeleteWithPin(BuildContext context) async {
    final pinCtrl = TextEditingController();
    bool verified = false;

    final hasPin = await UserDao.hasPin();
    if (!hasPin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN is not set')),
      );
      return false;
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Enter PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final ok = await UserDao.login(pinCtrl.text.trim());
              if (ok) {
                verified = true;
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid PIN')),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    return verified;
  }


  Future<void> _showEditProductDialog(
      Map<String, dynamic> row) async {
    final formKey = GlobalKey<FormState>();

    final qtyCtrl =
    TextEditingController(text: row['quantity'].toString());
    final priceCtrl =
    TextEditingController(text: row['price'].toString());

    final oldQty = (row['quantity'] as num).toDouble();
    final transactionId = row['id'];
    final productId = row['product_id'];

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Sale'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration:
                const InputDecoration(labelText: 'Quantity'),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter qty';
                  if (double.tryParse(v) == null)
                    return 'Invalid number';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration:
                const InputDecoration(labelText: 'Price'),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter price';
                  if (double.tryParse(v) == null)
                    return 'Invalid number';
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

              final newQty =
              double.parse(qtyCtrl.text.trim());
              final newPrice =
              double.parse(priceCtrl.text.trim());

              await PartyDao.updateProductTransaction(
                transactionId: transactionId,
                productId: productId,
                oldQty: oldQty,
                newQty: newQty,
                newPrice: newPrice,
              );

              Navigator.pop(context);

              loading = true;
              await _load();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTransaction(int transactionId) async {
    final ok = await _confirmDeleteWithPin(context);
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
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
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

    final isCustomer = party!['type'] == 'customer';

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

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCFD7E7)),
                      ),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          /// LEFT SIDE (UNCHANGED)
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
                      ? Colors.grey
                      : isCustomer
                      ? Colors.green
                      : Colors.red,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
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
          child: DataTable(
            columnSpacing: 24,
            columns: const [
              DataColumn(label: Text('DATE')),
              DataColumn(label: Text('MODE')),
              DataColumn(label: Text('BILL')),
              DataColumn(label: Text('DETAIL')),
              DataColumn(label: Text('AMOUNT')),
              DataColumn(label: Text('ACTION')), // 🔥 NEW
            ],
            rows: cashRows.map((r) {
              final amount = (r['cash_amount'] as num).toDouble();
              final isIn = r['cash_type'] == 'in';
              final paymentType = (r['payment_type'] ?? 'cash').toString();

              // 🔥 Settlement = editable/deletable
              final bool isSettlement = (r['total'] ?? 0) == 0;
              final int transactionId = r['id'];

              String detail;
              if (paymentType == 'cash') {
                detail = 'Cash';
              } else {
                final parts = <String>[];
                if (r['bank_name'] != null) parts.add(r['bank_name']);
                if (r['account'] != null) parts.add('Acc: ${r['account']}');
                if (r['transaction_ref'] != null) parts.add('Ref: ${r['transaction_ref']}');
                detail = parts.isEmpty ? 'Bank' : parts.join(' | ');
              }

              return DataRow(
                cells: [
                  DataCell(Text(
                    (r['payment_date'] ?? r['created_at'])
                        .toString()
                        .split('T')
                        .first,
                  )),
                  DataCell(Text(paymentType.toUpperCase())),
                  DataCell(Text(r['bill_no'] ?? '-')),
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

                  /// 🔥 ACTION
                  DataCell(
                    isSettlement
                        ? IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      tooltip: 'Delete entry',
                      onPressed: () async {
                        final ok = await _confirmDeleteWithPin(context);
                        if (!ok) return;

                        await _deleteSingleCashEntry(transactionId);
                      },

                    )
                        : const Text(
                      '-',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
              );
            }).toList(),

          ),
        ),
      ],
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

        return Card(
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
                _qtyChip('Purchased', purchased, Colors.blue),
                _qtyChip('Sold', sold, Colors.red),
                _qtyChip('Remaining', remaining, Colors.green),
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

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            title: Text(
                              'Container: ${b['container_no'] ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              'Purchased: $purchased   '
                                  'Sold: $sold   '
                                  'Remaining: $remaining   '
                                  'Rate: Rs ${rate.toStringAsFixed(0)}',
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
      child: DataTable(
        columnSpacing: 24,
        columns: const [
          DataColumn(label: Text('PRODUCT')),
          DataColumn(label: Text('BILL')),
          DataColumn(label: Text('SOLD QTY')),
          DataColumn(label: Text('UNIT PRICE')),
          DataColumn(label: Text('TOTAL')),
          DataColumn(label: Text('ACTION')), // ✅ NEW
        ],
        rows: productRows.map((r) {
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
                  style: const TextStyle(fontWeight: FontWeight.bold),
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
                      icon: const Icon(Icons.delete,
                          size: 20, color: Colors.red),
                      tooltip: 'Delete',
                      onPressed: () => _deleteTransaction(transactionId),
                    ),
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _ledgerTableContainer(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    );
  }
}
