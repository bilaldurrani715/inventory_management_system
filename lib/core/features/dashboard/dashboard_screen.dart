import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../database/user_dao.dart';
import '../../routes/app_routes.dart';
import '../../services/transaction_service.dart';
import '../../widgets/sidebar.dart';
import 'dashboard_dao.dart';

/* ========================= BREAKPOINTS ========================= */

const double kTabletWidth = 900;
const double kDesktopWidth = 1200;

final NumberFormat _currency = NumberFormat.decimalPattern('en_PK');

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
        final showSidebar = width >= kTabletWidth;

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

                      width >= kDesktopWidth
                          ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _RecentSection(
                              title: 'Recent Sales',
                              rows: recentSales,
                              onRefresh: _loadDashboard,
                              isSale: true,
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            child: _RecentSection(
                              title: 'Recent Purchases',
                              rows: recentPurchases,
                              onRefresh: _loadDashboard,
                              isSale: false,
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
                            isSale: true,
                          ),
                          const SizedBox(height: 24),
                          _RecentSection(
                            title: 'Recent Purchases',
                            rows: recentPurchases,
                            onRefresh: _loadDashboard,
                            isSale: false,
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
        Text('Dashboard',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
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
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.4,
      ),
      children: [
        _card('Total Products', '$totalProducts', Icons.inventory_2, Colors.blue),
        _card('Receivable', 'Rs ${_currency.format(receivable)}',
            Icons.arrow_downward, Colors.green),
        _card('Payable', 'Rs ${_currency.format(payable)}',
            Icons.arrow_upward, Colors.red),
        _card('Stock Value', 'Rs ${_currency.format(stockValue)}',
            Icons.store, Colors.deepPurple),
      ],
    );
  }

  Widget _card(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Colors.black54)),
              Icon(icon, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}

/* ========================= DAILY STATS ========================= */

class _DailyStats extends StatelessWidget {
  final double sales;
  final double purchases;

  const _DailyStats({required this.sales, required this.purchases});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _miniCard('Today Sales', sales, Colors.green)),
        const SizedBox(width: 16),
        Expanded(child: _miniCard('Today Purchases', purchases, Colors.red)),
      ],
    );
  }

  Widget _miniCard(String title, double value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCFD7E7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 6),
          Text('Rs ${_currency.format(value)}',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: color)),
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
  final bool isSale;

  const _RecentSection({
    required this.title,
    required this.rows,
    required this.onRefresh,
    required this.isSale,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        rows.isEmpty
            ? const Center(child: Text('No records'))
            : _ExpandableTxList(
          title: title,
          rows: rows,
          onRefresh: onRefresh,
          isSale: isSale,
        ),
      ],
    );
  }
}

/* ========================= EXPANDABLE LIST ========================= */

class _ExpandableTxList extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final VoidCallback onRefresh;
  final bool isSale;
  final String title;

  const _ExpandableTxList({
    required this.rows,
    required this.onRefresh,
    required this.isSale,
    required this.title
  });

  @override
  Widget build(BuildContext context) {
    final Map<int, List<Map<String, dynamic>>> grouped = {};

    for (final r in rows) {
      final txId = r['transaction_id'] as int;
      grouped.putIfAbsent(txId, () => []).add(r);
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: grouped.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final txId = grouped.keys.elementAt(index);
        final items = grouped[txId]!;
        final head = items.first;

        return Card(
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: ExpansionTile(
            title: Text(
              _s(head['party_name'],
                  isSale ? 'Customer' : 'Supplier'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: title != 'Recent Purchases'?
            Text(
              'Bill No: ${_s(head['bill_no'])}  •  '
                  'Total: Rs ${_currency.format((head['total'] as num?) ?? 0)}',
            )
            : Text(
              'Batch No: ${_s(head['bill_no'])}  •  '
                  'Total: Rs ${_currency.format((head['total'] as num?) ?? 0)}',
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'edit') {
                  await Navigator.pushNamed(
                    context,
                    AppRoutes.transactionEdit,
                    arguments: txId,
                  );
                  onRefresh();
                }
                if (v == 'delete') {
                  final ok = await _confirmDeleteWithPin(context);
                  if (!ok) return;

                  try {
                    await TransactionService.deleteTransaction(txId);
                    onRefresh();

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Transaction deleted successfully'),
                        backgroundColor: Colors.green,
                      ),
                    );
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
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
            children: items.map((i) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_s(i['product_name']),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600)),
                    Text(
                      'Qty: ${_s(i['quantity'])} ${_s(i['sale_unit'])}  |  '
                          'Price: Rs ${_s(i['price'])}',
                    ),
                    if (isSale)
                      Text(
                        'Container: ${_s(i['container_no'])}',
                        style:
                        const TextStyle(color: Colors.black54),
                      ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

/* ========================= HELPERS ========================= */

String _s(dynamic v, [String fallback = '-']) {
  if (v == null) return fallback;
  if (v is String && v.trim().isEmpty) return fallback;
  return v.toString();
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
