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
                                title: Text(
                                  sale['customer_name'] ??
                                      'Unknown Customer',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding:
                                  const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Total: Rs ${sale['total']}\n'
                                        'Date: ${sale['created_at']
                                        .toString()
                                        .split('T')
                                        .first}',
                                  ),
                                ),
                                trailing: ElevatedButton(
                                  onPressed: releasing
                                      ? null
                                      : () => _confirmRelease(
                                    sale['id'] as int,
                                  ),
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
