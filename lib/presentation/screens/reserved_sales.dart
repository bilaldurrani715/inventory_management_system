import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_confirm_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/screens/completed_reserved_sales_screen.dart';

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

  Future<void> _deleteSale(int txId) async {
    final ok = await AppConfirmDialog.show(
      context: context,
      title: 'Delete Reserved Sale',
      message:
      'Are you sure you want to delete this reserved sale?\n\n'
          'This will restore reserved stock.',
      confirmText: 'Delete',
      icon: Icons.delete_outline,
    );

    if (ok != true) return;

    try {
      await TransactionService.deleteTransaction(txId);

      if (!mounted) return;

      await _loadReservedSales();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reserved sale deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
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
    final ok = await AppConfirmDialog.show(
      context: context,
      title: 'Release Product',
      message:
      'Are you sure you want to release this reserved sale?\n\n'
          'This will mark the sale as completed.',
      confirmText: 'Release',
      icon: Icons.inventory,
      confirmColor: null,
    );

    if (!ok) return;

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
        title: Column(
          children: [
            Text('Release ${item['product_name']}'),
            Text('Remaning ${item['quantity']}',
              style: Theme.of(context).textTheme.bodySmall,)
          ],
        ),
        content: AppTextField(
          controller: qtyCtrl,
          label: 'Release Quantity',
          keyboardType: TextInputType.number,
          helperText:
          'Reserved: ${item['quantity']} ${item['sale_unit']}',
        ),
        actions: [
          AppButton(
            text: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            text: 'Release',
            onPressed: () => Navigator.pop(context, true),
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
                          style: Theme.of(context).textTheme.titleSmall!
                      ),
                      Text(
                        'Reserved: ${i['quantity']} ${i['sale_unit']}',
                          style: Theme.of(context).textTheme.bodySmall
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
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: AppCard(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reserved Sale Details',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                _row('Transaction ID', '$txId'),
                _row('Date', data['created_at'].toString().split('T').first),
                _row('Total', 'Rs ${data['total']}'),
                const Divider(height: 24),
                Text(
                  'Products',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...items.map((i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i['product_name'],
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        'Qty: ${i['quantity']} ${i['sale_unit']}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        'Rs ${i['price']}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: AppButton(
                    text: 'Close',
                    variant: AppButtonVariant.text,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        ),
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
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text('Reserved Sales', style: TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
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
                      if (showSidebar) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Reserved Sales',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                    const CompletedReservedSalesScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Completed'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (!showSidebar) ...[
                         Align(
                           alignment: Alignment.centerRight,
                           child: TextButton.icon(
                             onPressed: () {
                               Navigator.push(
                                 context,
                                 MaterialPageRoute(
                                   builder: (_) =>
                                   const CompletedReservedSalesScreen(),
                                 ),
                               );
                             },
                             icon: const Icon(Icons.check_circle_outline),
                             label: const Text('View Completed'),
                           ),
                         ),
                         const SizedBox(height: 8),
                      ],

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

                            return AppCard(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => _showSaleDetails(sale['id'] as int),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sale['customer_name'] ?? 'Unknown Customer',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium!
                                                .copyWith(fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Total: Rs ${sale['total']}',
                                            style: Theme.of(context).textTheme.bodyMedium,
                                          ),
                                          Text(
                                            'Date: ${sale['created_at'].toString().split('T').first}',
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  const SizedBox(width: 12),

                                  /// 🔹 ACTION BUTTONS
                                  Column(
                                    children: [
                                      AppButton(
                                        text: 'Release',
                                        isLoading: releasing,
                                        onPressed: releasing
                                            ? null
                                            : () => _handleReleaseFlow(sale['id'] as int),
                                      ),
                                      const SizedBox(height: 6),

                                      AppButton(
                                        text: 'Edit',
                                        variant: AppButtonVariant.outline,
                                        onPressed: () async {
                                          await Navigator.pushNamed(
                                            context,
                                            AppRoutes.transactionEdit,
                                            arguments: sale['id'],
                                          );
                                          _loadReservedSales();
                                        },
                                      ),
                                      const SizedBox(height: 6),

                                      AppButton(
                                        text: 'Delete',
                                        variant: AppButtonVariant.text,
                                        onPressed: () => _deleteSale(sale['id'] as int),
                                      ),
                                    ],
                                  ),
                                ],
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


  Widget _row(String label, String value) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}



