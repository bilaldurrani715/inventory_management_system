import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../database/user_dao.dart';
import '../../routes/app_routes.dart';
import '../../widgets/sidebar.dart';
import '../transaction_edit_screen.dart';
import 'dashboard_dao.dart';

/* ========================= BREAKPOINTS ========================= */

const double kTabletWidth = 900;
const double kDesktopWidth = 1200;
final NumberFormat _currency =
NumberFormat.decimalPattern('en_PK');


/* ========================= DASHBOARD SCREEN ========================= */

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool loading = true;

  int totalProducts = 0;
  double totalReceivable = 0;
  double totalPayable = 0;
  double totalStockValue = 0;
  double cashInHand = 0;

  double todaysSales = 0;
  double todaysPurchases = 0;

  List<Map<String, dynamic>> recentSales = [];
  List<Map<String, dynamic>> recentPurchases = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }



  Future<void> _loadDashboard() async {
    totalProducts = await DashboardDao.totalProducts();
    totalReceivable = await DashboardDao.totalReceivable();
    totalPayable = await DashboardDao.totalPayable();
    totalStockValue = await DashboardDao.totalStockValue();
    cashInHand = await DashboardDao.cashInHand();

    todaysSales = await DashboardDao.todaysSales();
    todaysPurchases = await DashboardDao.todaysPurchases();

    recentSales = await DashboardDao.recentSales();
    recentPurchases = await DashboardDao.recentPurchases();

    if (mounted) setState(() => loading = false);
  }

  // Future<bool> _confirmDeleteWithPin(BuildContext context) async {
  //   final pinCtrl = TextEditingController();
  //   bool verified = false;
  //
  //   final hasPin = await UserDao.hasPin();
  //   if (!hasPin) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text('PIN not set')),
  //     );
  //     return false;
  //   }
  //
  //   await showDialog(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (_) => AlertDialog(
  //       title: const Text('Confirm Delete'),
  //       content: TextField(
  //         controller: pinCtrl,
  //         obscureText: true,
  //         keyboardType: TextInputType.number,
  //         decoration: const InputDecoration(labelText: 'Enter PIN'),
  //       ),
  //       actions: [
  //         TextButton(
  //           onPressed: () => Navigator.pop(context),
  //           child: const Text('Cancel'),
  //         ),
  //         ElevatedButton(
  //           child: const Text('Delete'),
  //           onPressed: () async {
  //             final ok = await UserDao.login(pinCtrl.text.trim());
  //             if (ok) {
  //               verified = true;
  //               Navigator.pop(context);
  //             } else {
  //               ScaffoldMessenger.of(context).showSnackBar(
  //                 const SnackBar(content: Text('Invalid PIN')),
  //               );
  //             }
  //           },
  //         ),
  //       ],
  //     ),
  //   );
  //
  //   return verified;
  // }


  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.dashboard),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.dashboard),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: ListView(
                    children: [
                      const _Header(),
                      const SizedBox(height: 24),

                      _StatsGrid(
                        totalProducts: totalProducts,
                        receivable: totalReceivable,
                        payable: totalPayable,
                        stockValue: totalStockValue,
                        cashInHand: cashInHand,
                      ),

                      const SizedBox(height: 24),

                      _DailyStats(
                        sales: todaysSales,
                        purchases: todaysPurchases,
                      ),

                      const SizedBox(height: 32),

                      /// RECENT TABLES (STACK / SIDE BY SIDE)
                      width >= kDesktopWidth
                          ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _RecentSection(
                              title: 'Recent Sales',
                              rows: recentSales,
                              onRefresh: _loadDashboard,
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            child: _RecentSection(
                              title: 'Recent Purchases',
                              rows: recentPurchases,
                              onRefresh: _loadDashboard,
                            ),
                          ),
                        ],
                      )
                          : Column(
                        children: [
                          _RecentSection(
                            title: 'Recent Sales',
                            rows: recentSales,
                            onRefresh: _loadDashboard,
                          ),
                          const SizedBox(height: 24),
                          _RecentSection(
                            title: 'Recent Purchases',
                            rows: recentPurchases,
                            onRefresh: _loadDashboard,
                          ),
                        ],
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

/* ========================= HEADER ========================= */

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dashboard',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 4),
        Text('Business overview'),
      ],
    );
  }
}

/* ========================= STATS GRID ========================= */

class _StatsGrid extends StatelessWidget {
  final int totalProducts;
  final double receivable;
  final double payable;
  final double stockValue;
  final double cashInHand;

  const _StatsGrid({
    required this.totalProducts,
    required this.receivable,
    required this.payable,
    required this.stockValue,
    required this.cashInHand,
  });


  @override
  Widget build(BuildContext context) {
    final cards = [
      _card('Total Products', '$totalProducts', Icons.inventory_2, Colors.blue),
      _card('Receivable', 'Rs ${_currency.format(receivable)}',
          Icons.arrow_downward, Colors.green),
      _card('Payable', 'Rs ${_currency.format(payable)}',
          Icons.arrow_upward, Colors.red),
      _card('Stock Value', 'Rs ${_currency.format(stockValue)}',
          Icons.store, Colors.deepPurple),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1.4,
      ),
      itemBuilder: (_, i) => cards[i],
    );
  }

  Widget _card(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black54),
                ),
              ),
              Icon(icon, color: color),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ========================= DAILY STATS ========================= */

class _DailyStats extends StatelessWidget {
  final double sales;
  final double purchases;

  const _DailyStats({
    required this.sales,
    required this.purchases,
  });


  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        return constraints.maxWidth < 600
            ? Column(
          children: [
            _miniCard('Today Sales', sales, Colors.green),
            const SizedBox(height: 16),
            _miniCard('Today Purchases', purchases, Colors.red),
          ],
        )
            : Row(
          children: [
            Expanded(
              child:
              _miniCard('Today Sales', sales, Colors.green),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _miniCard(
                  'Today Purchases', purchases, Colors.red),
            ),
          ],
        );
      },
    );
  }

  Widget _miniCard(String title, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 8),
          Text(
            'Rs ${_currency.format(value)}',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/* ========================= RECENT SECTION ========================= */

class _RecentSection extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> rows;
  final VoidCallback onRefresh;

  const _RecentSection({
    required this.title,
    required this.rows,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCFD7E7)),
          ),
          child: rows.isEmpty
              ? const Center(child: Text('No records'))
              : _table(context, rows, onRefresh),
        ),
      ],
    );
  }
}

/* ========================= DATA TABLE ========================= */

Widget _table(
    BuildContext context,
    List<Map<String, dynamic>> rows,
    VoidCallback onRefresh,
    ) {
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      columnSpacing: 32,
      columns: const [
        DataColumn(label: Text('ID')),
        DataColumn(label: Text('Product')),
        DataColumn(label: Text('Qty')),
        DataColumn(label: Text('Amount')),
        DataColumn(label: Text('Date')),
        DataColumn(label: Text('Actions')), // 🔥 NEW
      ],
      rows: rows.map((r) {
        final date = r['created_at']?.toString().split('T').first ?? '-';
        final total = (r['total'] as num?)?.toDouble() ?? 0;

        return DataRow(cells: [
          DataCell(Text('${r['transaction_id']}')),
          DataCell(SizedBox(
            width: 120,
            child: Text(
              r['product'] ?? '-',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          )),
          DataCell(Text('${r['quantity'] ?? 0}')),
          DataCell(Text(
            'Rs ${_currency.format(total)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          )),
          DataCell(Text(date)),

          /// 🔥 ACTIONS
          DataCell(Row(
            children: [
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blue),
                tooltip: 'Edit',
                onPressed: () async {
                  final txId = r['transaction_id'] as int;

                  await Navigator.pushNamed(
                    context,
                    AppRoutes.transactionEdit,
                    arguments: txId,
                  );


                  // 🔥 refresh dashboard AFTER edit
                  onRefresh();
                },
              ),

              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                tooltip: 'Delete',
                onPressed: () async {
                  final txId = r['transaction_id'] as int;
                  final ok = await _confirmDeleteWithPin(context);
                  if (!ok) return;

                  try {
                    await DashboardDao.deleteTransaction(txId);

                    if (!context.mounted) return;


                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Transaction deleted successfully'),
                      ),
                    );

                  } catch (e) {
                    if (!context.mounted) return;


                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          e.toString().replaceFirst('Exception: ', ''),
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }

                  onRefresh();
                },
              ),
            ],
          )),
        ]);
      }).toList(),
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


