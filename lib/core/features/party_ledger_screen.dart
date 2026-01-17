import 'package:flutter/material.dart';
import '../../../database/party_dao.dart';
import '../routes/app_routes.dart';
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

    return _ledgerTableContainer(
      context,
      child: DataTable(
        columnSpacing: 24,
        columns: const [
          DataColumn(label: Text('DATE')),
          DataColumn(label: Text('MODE')),
          DataColumn(label: Text('DETAIL')),
          DataColumn(label: Text('AMOUNT')),
        ],
        rows: cashRows.map((r) {
          final amount = (r['cash_amount'] as num).toDouble();
          final isIn = r['cash_type'] == 'in';

          final String paymentType = (r['payment_type'] ?? 'cash').toString();

          /// 🔥 BUILD DETAIL TEXT (NOT HARDCODED)
          String detail;
          if (paymentType == 'cash') {
            detail = 'Cash';
          } else {
            final bank = r['bank_name'];
            final account = r['account'];
            final ref = r['transaction_ref'];

            final parts = <String>[];

            if (bank != null && bank.toString().isNotEmpty) {
              parts.add(bank.toString());
            }
            if (account != null && account.toString().isNotEmpty) {
              parts.add('Acc: $account');
            }
            if (ref != null && ref.toString().isNotEmpty) {
              parts.add('Ref: $ref');
            }

            detail = parts.isEmpty ? 'Bank' : parts.join(' | ');
          }

          return DataRow(
            cells: [
              DataCell(
                Text(
                  (r['payment_date'] ?? r['created_at'])
                      .toString()
                      .split('T')
                      .first,
                ),
              ),
              DataCell(Text(paymentType.toUpperCase())),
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
            ],
          );
        }).toList(),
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
                        return ListTile(
                          dense: true,
                          title: Text(
                            'Batch: ${b['container_no'] ?? '-'}',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            'Purchased: ${b['purchased']}   '
                                'Sold: ${b['sold']}   '
                                'Remaining: ${b['remaining']}',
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
          DataColumn(label: Text('SOLD QTY')),
          DataColumn(label: Text('UNIT PRICE')),
          DataColumn(label: Text('TOTAL')),
        ],
        rows: productRows.map((r) {
          final qty = (r['quantity'] as num).toDouble();
          final price = (r['price'] as num).toDouble();
          final total = qty * price;

          return DataRow(
            cells: [
              DataCell(Text(r['product_name'])),
              DataCell(Text(qty.toStringAsFixed(2))),
              DataCell(Text('Rs ${price.toStringAsFixed(0)}')),
              DataCell(
                Text(
                  'Rs ${total.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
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
