import 'package:flutter/material.dart';
import '../../../database/database_helper.dart';
import '../../../database/transaction_dao.dart';
import '../routes/app_routes.dart';
import '../widgets/sidebar.dart';

/* =========================
 * BREAKPOINT
 * ========================= */

const double kTabletWidth = 900;

/* =========================
 * RESERVED SALES SCREEN
 * ========================= */

class ReservedSalesScreen extends StatefulWidget {
  const ReservedSalesScreen({super.key});

  @override
  State<ReservedSalesScreen> createState() => _ReservedSalesScreenState();
}

class _ReservedSalesScreenState extends State<ReservedSalesScreen> {
  List<Map<String, dynamic>> reservedSales = [];
  bool loading = true;
  bool releasing = false;

  @override
  void initState() {
    super.initState();
    _loadReservedSales();
  }

  /* =========================
   * LOAD DATA
   * ========================= */

  Future<void> _loadReservedSales() async {
    setState(() => loading = true);

    final db = await DatabaseHelper.instance.database;

    reservedSales = await db.rawQuery('''
      SELECT 
        t.id,
        t.total,
        t.created_at,
        p.name AS customer_name
      FROM transactions t
      LEFT JOIN parties p ON p.id = t.party_id
      WHERE t.type = 'sale'
        AND t.sale_status = 'RESERVED'
      ORDER BY t.created_at DESC
    ''');

    setState(() => loading = false);
  }

  /* =========================
   * RELEASE FLOW
   * ========================= */

  Future<void> _confirmRelease(int txId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Release Product'),
        content: const Text(
          'Are you sure you want to release this reserved sale?\n\n'
              'This will mark the sale as completed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Release'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => releasing = true);

    try {
      await TransactionDao.releaseReservedSale(txId);
      await _loadReservedSales();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product released successfully')),
      );
    } finally {
      if (mounted) setState(() => releasing = false);
    }
  }

  Future<void> _handleReleaseFlow(int txId) async {
    final data = await TransactionDao.getTransactionWithItems(txId);
    final items = List<Map<String, dynamic>>.from(data['items']);

    if (!mounted) return;

    if (items.length == 1) {
      await _releaseSingleProduct(txId, items.first);
    } else {
      await _releaseMultipleProducts(txId, items);
    }

    await _loadReservedSales();
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _releaseSingleProduct(
      int txId,
      Map<String, dynamic> item,
      ) async {
    final qtyCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Release ${item['product_name']}'),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Release Quantity',
            helperText:
            'Reserved: ${item['quantity']} ${item['sale_unit']}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Release'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final qty = double.tryParse(qtyCtrl.text) ?? 0;
    final maxQty = (item['quantity'] as num).toDouble();

    if (qty <= 0 || qty > maxQty) {
      _msg('Invalid release quantity');
      return;
    }

    await TransactionDao.releaseReservedItem(
      transactionId: txId,
      itemId: item['item_id'],
      releaseQty: qty,
    );

    _msg('Product released successfully');
  }


  Future<void> _releaseMultipleProducts(
      int txId,
      List<Map<String, dynamic>> items,
      ) async {
    final Map<int, TextEditingController> ctrls = {
      for (final i in items)
        i['item_id'] as int: TextEditingController()
    };


    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Release Products'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              children: items.map((i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i['product_name'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Reserved: ${i['quantity']} ${i['sale_unit']}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      TextField(
                        controller: ctrls[i['item_id']],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Release Quantity',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Release Selected'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    for (final i in items) {
      final itemId = i['item_id'] as int; // ✅ single source of truth

      final qty =
          double.tryParse(ctrls[itemId]!.text) ?? 0;

      final maxQty = (i['quantity'] as num).toDouble();

      if (qty <= 0) continue;

      if (qty > maxQty) {
        _msg('Invalid quantity for ${i['product_name']}');
        return;
      }

      await TransactionDao.releaseReservedItem(
        transactionId: txId,
        itemId: itemId,
        releaseQty: qty,
      );
    }


    _msg('Products released successfully');
  }


  Future<void> _showSaleDetails(int txId) async {
    final data = await TransactionDao.getTransactionWithItems(txId);

    final items = List<Map<String, dynamic>>.from(data['items']);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reserved Sale Details'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row('Transaction ID', '$txId'),
                _row(
                  'Date',
                  data['created_at'].toString().split('T').first,
                ),
                _row('Total', 'Rs ${data['total']}'),

                const Divider(height: 24),

                const Text(
                  'Products',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),

                ...items.map((i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              i['product_name'],
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Qty: ${i['quantity']} ${i['sale_unit']}',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Rs ${i['price']}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                )),

              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }


  /* =========================
   * UI
   * ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.reservedSales),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.reservedSales),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      /// =========================
                      /// PAGE HEADER (MATCHES OTHER SCREENS)
                      /// =========================
                      const Text(
                        'Reserved Sales',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 16),

                      /// =========================
                      /// CONTENT
                      /// =========================
                      Expanded(
                        child: loading
                            ? const Center(
                          child: CircularProgressIndicator(),
                        )
                            : reservedSales.isEmpty
                            ? const Center(
                          child: Text(
                            'No reserved sales found',
                            style: TextStyle(fontSize: 16),
                          ),
                        )
                            : ListView.separated(
                          itemCount: reservedSales.length,
                          separatorBuilder: (_, __) =>
                          const SizedBox(height: 8),
                          itemBuilder: (context, i) {
                            final sale = reservedSales[i];

                            return Card(
                              elevation: 2,
                              child: ListTile(
                                onTap: () => _showSaleDetails(sale['id'] as int),
                                title: Text(
                                  sale['customer_name'] ?? 'Unknown Customer',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Total: Rs ${sale['total']}\n'
                                        'Date: ${sale['created_at'].toString().split('T').first}',
                                  ),
                                ),
                                trailing: ElevatedButton(
                                  onPressed: releasing
                                      ? null
                                      : () => _handleReleaseFlow(sale['id'] as int),

                                  child: const Text('Release'),
                                ),
                              ),

                            );
                          },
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
}

Widget _row(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );


}

