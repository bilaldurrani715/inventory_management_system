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
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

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
  String _userRole = 'SUPER_ADMIN';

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

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reserved sale deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  /* =========================
   * LOAD DATA
   * ========================= */

  Future<void> _loadReservedSales() async {
    _userRole = await UserDao.getUserRole();
    setState(() => loading = true);

    final db = await DatabaseHelper.instance.database;

    reservedSales = await db.rawQuery('''
      SELECT 
        t.id,
        t.total,
        t.created_at,
        p.name AS customer_name,
        (SELECT COUNT(*) FROM transaction_items ti WHERE ti.transaction_id = t.id AND ti.batch_id IS NOT NULL AND ti.is_deleted = 0) as batch_count
      FROM transactions t
      LEFT JOIN parties p ON p.id = t.party_id
      WHERE t.type = 'sale'
        AND t.sale_status = 'RESERVED'
        AND t.is_deleted = 0
      ORDER BY t.created_at DESC
    ''');

    setState(() => loading = false);
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /* =========================
   * RELEASE FLOW
   * ========================= */

  Future<void> _handleReleaseFlow(int txId) async {
    AppLogger.i('📦 _handleReleaseFlow started for TX: $txId');
    final data = await TransactionDao.getTransactionWithItems(txId);

    // Show all items in the reservation
    final items = List<Map<String, dynamic>>.from(data['items']);
    AppLogger.i('🔍 Found ${items.length} total items in reservation');

    if (items.isEmpty) {
      _msg('All items are already released');
      return;
    }

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Release Reserved Items'),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Select a product to release from stock:'),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      title: Text(item['product_name']),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reserved: ${item['quantity']} ${item['sale_unit']}',
                          ),
                          if (item['batch_id'] != null)
                            const Text(
                              'Status: Old Flow (Batch Assigned)',
                              style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.pop(context);
                        _showDetailedReleaseDialog(txId, item);
                      },
                    );
                  },
                ),
              ),
            ],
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

    await _loadReservedSales();
  }

  Future<void> _showDetailedReleaseDialog(
    int txId,
    Map<String, dynamic> item,
  ) async {
    final isAlreadyBatched = item['batch_id'] != null;
    int? selectedSupplierId;
    int? selectedBatchId = item['batch_id'];
    List<Map<String, dynamic>> suppliers = [];
    List<Map<String, dynamic>> batches = [];
    final qtyCtrl = TextEditingController(text: item['quantity'].toString());

    // Load initial suppliers only if needed
    if (!isAlreadyBatched) {
      AppLogger.i('💎 Loading suppliers for Product: ${item['product_id']}');
      suppliers = await StockBatchDao.getSuppliersByProduct(
        productId: item['product_id'],
      );
    }

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Release ${item['product_name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isAlreadyBatched)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.history, color: Colors.orange),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Old Flow detected: This item already has a batch and stock was deducted. Releasing will only clear the reservation tally.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Supplier Dropdown
                  DropdownButtonFormField<int>(
                    initialValue: selectedSupplierId,
                    decoration: const InputDecoration(
                      labelText: 'Source Supplier',
                    ),
                    items: suppliers
                        .map(
                          (s) => DropdownMenuItem<int>(
                            value: s['id'],
                            child: Text(s['name']),
                          ),
                        )
                        .toList(),
                    onChanged: (v) async {
                      selectedSupplierId = v;
                      selectedBatchId = null;
                      batches = await StockBatchDao.getBatchesForSale(
                        productId: item['product_id'],
                        supplierId: v!,
                      );
                      setDialogState(() {});
                    },
                  ),
                  const SizedBox(height: 16),

                  // Batch Dropdown
                  if (selectedSupplierId != null)
                    DropdownButtonFormField<int>(
                      initialValue: selectedBatchId,
                      decoration: const InputDecoration(
                        labelText: 'Batch / Container',
                      ),
                      items: batches
                          .map(
                            (b) => DropdownMenuItem<int>(
                              value: b['id'],
                              child: Text(
                                '${b['container_no']} (Avail: ${b['remaining_qty']})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setDialogState(() => selectedBatchId = v),
                    ),
                ],

                const SizedBox(height: 16),

                // Quantity Field
                AppTextField(
                  controller: qtyCtrl,
                  label: 'Release Quantity',
                  keyboardType: TextInputType.number,
                  helperText:
                      'Max Reserved: ${item['quantity']} ${item['sale_unit']}',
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
              onPressed: (selectedBatchId == null)
                  ? null
                  : () async {
                      final qty = double.tryParse(qtyCtrl.text) ?? 0;
                      final maxReserved = (item['quantity'] as num).toDouble();

                      if (qty <= 0 || qty > maxReserved) {
                        _msg('Invalid quantity');
                        return;
                      }

                      if (!isAlreadyBatched) {
                        final selectedBatch = batches.firstWhere(
                          (b) => b['id'] == selectedBatchId,
                        );
                        final availQty = (selectedBatch['remaining_qty'] as num)
                            .toDouble();

                        // Calculate base quantity required for validation
                        final originalBaseQty = (item['base_quantity'] as num)
                            .toDouble();
                        final originalSaleQty = (item['quantity'] as num)
                            .toDouble();
                        final releaseBaseQty =
                            (originalBaseQty / (originalSaleQty + 0.0000001)) *
                            qty;

                        if (releaseBaseQty > (availQty + 0.0001)) {
                          _msg(
                            'Not enough stock in selected batch (Available: $availQty)',
                          );
                          return;
                        }
                      }

                      try {
                        AppLogger.i(
                          '🚀 Releasing Qty: $qty from Batch: $selectedBatchId',
                        );
                        await TransactionDao.releaseReservedItem(
                          transactionId: txId,
                          itemId: item['item_id'],
                          releaseQty: qty,
                          batchId: selectedBatchId!,
                        );
                        if (context.mounted) Navigator.pop(context);
                        _msg('Stock released successfully');
                      } catch (e, stack) {
                        AppLogger.e('❌ Release ERROR: $e', e, stack);
                        _msg(e.toString().replaceFirst('Exception: ', ''));
                      }
                    },
              child: const Text('Confirm Release'),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
  }

  Future<void> _showSaleDetails(int txId) async {
    final data = await TransactionDao.getTransactionWithItems(txId);

    final items = List<Map<String, dynamic>>.from(data['items']);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                ...items.map(
                  (i) => Padding(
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
                  ),
                ),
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
                  title: const Text(
                    'Reserved Sales',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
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
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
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
                            ? const Center(child: CircularProgressIndicator())
                            : RefreshIndicator(
                                onRefresh: _loadReservedSales,
                                child: reservedSales.isEmpty
                                    ? ListView(
                                        children: const [
                                          SizedBox(height: 100),
                                          Center(
                                            child: Text(
                                              'No reserved sales found',
                                              style: TextStyle(fontSize: 16),
                                            ),
                                          ),
                                        ],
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
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: InkWell(
                                                    onTap: () =>
                                                        _showSaleDetails(
                                                          sale['id'] as int,
                                                        ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          sale['customer_name'] ??
                                                              'Unknown Customer',
                                                          style: Theme.of(context)
                                                              .textTheme
                                                              .titleMedium!
                                                              .copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        Text(
                                                          'Total: Rs ${sale['total']}',
                                                          style:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .bodyMedium,
                                                        ),
                                                        Text(
                                                          'Date: ${sale['created_at'].toString().split('T').first}',
                                                          style: Theme.of(
                                                            context,
                                                          ).textTheme.bodySmall,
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
                                                          : () =>
                                                                _handleReleaseFlow(
                                                                  sale['id']
                                                                      as int,
                                                                ),
                                                    ),
                                                    const SizedBox(height: 6),

                                                    AppButton(
                                                      text: 'Edit',
                                                      variant: AppButtonVariant
                                                          .outline,
                                                      onPressed:
                                                          (sale['batch_count']
                                                                  as int) >
                                                              0
                                                          ? null // 🔥 Disable edit for old flow
                                                          : () async {
                                                              await Navigator.pushNamed(
                                                                context,
                                                                AppRoutes
                                                                    .transactionEdit,
                                                                arguments:
                                                                    sale['id'],
                                                              );
                                                              _loadReservedSales();
                                                            },
                                                    ),
                                                    if ((sale['batch_count']
                                                            as int) >
                                                        0)
                                                      const Padding(
                                                        padding:
                                                            EdgeInsets.only(
                                                              top: 4,
                                                            ),
                                                        child: Text(
                                                          'Old Flow: Edit Disabled',
                                                          style: TextStyle(
                                                            fontSize: 9,
                                                            color: Colors.grey,
                                                          ),
                                                        ),
                                                      ),
                                                    const SizedBox(height: 6),

                                                    if (_userRole != 'SALESMAN')
                                                      AppButton(
                                                        text: 'Delete',
                                                        variant:
                                                            AppButtonVariant.text,
                                                        onPressed: () =>
                                                            _deleteSale(
                                                              sale['id'] as int,
                                                            ),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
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
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
