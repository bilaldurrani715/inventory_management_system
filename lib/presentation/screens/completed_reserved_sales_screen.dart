import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_confirm_dialog.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

const double kTabletWidth = 900;

class CompletedReservedSalesScreen extends StatefulWidget {
  const CompletedReservedSalesScreen({super.key});

  @override
  State<CompletedReservedSalesScreen> createState() =>
      _CompletedReservedSalesScreenState();
}

class _CompletedReservedSalesScreenState
    extends State<CompletedReservedSalesScreen> {
  List<Map<String, dynamic>> sales = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadSales();
    CloudSyncService().syncFinishedTrigger.addListener(_loadSales);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadSales);
    super.dispose();
  }


  Future<void> _loadSales() async {
    setState(() => loading = true);

    try {
      final db = await DatabaseHelper.instance.database;

      sales = await db.rawQuery('''
  SELECT
    t.id AS transaction_id,
    t.total,
    t.created_at,
    t.release_date,
    p.name AS customer_name,

    ti.id AS item_id,
    ti.product_id,
    ti.quantity,
    ti.base_quantity,
    ti.sale_unit,
    ti.price,
    ti.batch_id,

    pr.name AS product_name

  FROM transactions t
  LEFT JOIN parties p ON p.id = t.party_id
  JOIN transaction_items ti ON ti.transaction_id = t.id
  LEFT JOIN products pr ON pr.id = ti.product_id

  WHERE t.type = 'sale'
    AND t.sale_mode = 'RESERVED'
    AND ti.batch_id IS NOT NULL

  ORDER BY t.created_at DESC, t.id DESC
''');

      if (!mounted) return;
    } catch (e) {
      AppLogger.e('CompletedReserved load error: $e', e);
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final Map<int, List<Map<String, dynamic>>> grouped = {};

    for (final row in sales) {
      final txId = row['transaction_id'] as int;
      grouped.putIfAbsent(txId, () => []).add(row);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text(
                    'Reserved Sales (Done)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : Sidebar(activeRoute: AppRoutes.reservedSales),
          body: Row(
            children: [
              if (showSidebar) Sidebar(activeRoute: AppRoutes.reservedSales),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showSidebar) ...[
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                Navigator.pop(context);
                              },
                              icon: Icon(Icons.arrow_back),
                            ),
                            Text(
                              'Completed Reserved Sales',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      Expanded(
                        child: loading
                            ? const Center(child: CircularProgressIndicator())
                            : sales.isEmpty
                            ? const Center(
                                child: Text(
                                  'No completed reserved sales',
                                  style: TextStyle(fontSize: 16),
                                ),
                              )
                            : ListView.separated(
                                itemCount: grouped.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final txId = grouped.keys.elementAt(index);
                                  final items = grouped[txId]!;
                                  if (items.isEmpty) {
                                    return const SizedBox.shrink();
                                  }

                                  final head = items.first;
                                  
                                  // Calculate subtotal of released items
                                  double subtotal = 0;
                                  for (var i in items) {
                                    subtotal += (i['quantity'] as num) * (i['price'] as num);
                                  }

                                  return AppCard(
                                    padding: EdgeInsets.zero,
                                    child: ExpansionTile(
                                      title: Text(
                                        head['customer_name'] ?? 'Unknown',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium!
                                            .copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      subtitle: Text(
                                        'Released Subtotal: Rs ${subtotal.toStringAsFixed(2)}  •  '
                                        'Date: ${head['created_at']?.toString().split('T').first ?? '-'}',
                                      ),
                                      children: items.map((i) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      i['product_name'],
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleSmall!
                                                          .copyWith(
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                    ),
                                                    Text(
                                                      '${loc?.qty ?? "Qty"}: ${i['quantity']} ${i['sale_unit']}',
                                                    ),
                                                    Text('Price: Rs ${i['price']}'),
                                                  ],
                                                ),
                                              ),
                                              TextButton.icon(
                                                onPressed: () async {
                                                  final ok = await AppConfirmDialog.show(
                                                    context: context,
                                                    title: loc?.undoRelease ?? 'Undo Release',
                                                    message: 'Are you sure you want to undo this release? Stock will be reserved again and physical stock restored to the batch.',
                                                    confirmText: 'Undo',
                                                    icon: Icons.undo,
                                                  );
                                                  if (ok == true) {
                                                    try {
                                                      await TransactionDao.undoReleaseItem(
                                                        transactionId: txId,
                                                        itemId: i['item_id'] as int,
                                                      );
                                                      _loadSales();
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(content: Text(loc?.releaseUndoneSuccessfully ?? 'Release undone successfully')),
                                                        );
                                                      }
                                                    } catch (e) {
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(content: Text('${loc?.error ?? "Error"}: $e')),
                                                        );
                                                      }
                                                    }
                                                  }
                                                },
                                                icon: const Icon(Icons.undo, color: Colors.orange),
                                                label: Text(loc?.undo ?? 'Undo', style: const TextStyle(color: Colors.orange)),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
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
