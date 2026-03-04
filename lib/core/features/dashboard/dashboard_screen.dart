import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../database/transaction_dao.dart';
import '../../../database/user_dao.dart';
import '../../routes/app_routes.dart';
import '../../services/transaction_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_textfield.dart';
import '../../widgets/dialogs/app_pin_dialog.dart';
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.dashboard),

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
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dashboard',
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text('Business overview', style: textTheme.bodyMedium),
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
        _card(
          context,
          'Total Products',
          '$totalProducts',
          Icons.inventory_2,
          AppColors.primary,
        ),
        _card(
          context,
          'Receivable',
          'Rs ${_currency.format(receivable)}',
          Icons.arrow_downward,
          AppColors.success,
        ),
        _card(
          context,
          'Payable',
          'Rs ${_currency.format(payable)}',
          Icons.arrow_upward,
          Theme.of(context).colorScheme.error,
        ),
        _card(
          context,
          'Stock Value',
          'Rs ${_currency.format(stockValue)}',
          Icons.store,
          AppColors.textDark,
        ),
      ],
    );
  }

  Widget _card(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color accentColor,
  ) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textLight,
                ),
              ),
              Icon(icon, color: accentColor),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: accentColor,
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

  const _DailyStats({required this.sales, required this.purchases});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _miniCard(context, 'Today Sales', sales, AppColors.success),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _miniCard(
            context,
            'Today Purchases',
            purchases,
            Theme.of(context).colorScheme.error,
          ),
        ),
      ],
    );
  }

  Widget _miniCard(
    BuildContext context,
    String title,
    double value,
    Color accentColor,
  ) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textLight),
          ),
          const SizedBox(height: 6),
          Text(
            'Rs ${_currency.format(value)}',
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: accentColor,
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
  final bool isSale;

  const _RecentSection({
    required this.title,
    required this.rows,
    required this.onRefresh,
    required this.isSale,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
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
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final Map<int, List<Map<String, dynamic>>> grouped = {};

    for (final r in rows) {
      final txId = r['transaction_id'] as int;
      grouped.putIfAbsent(txId, () => []).add(r);
    }

    final entries = grouped.entries.toList();

    // print('the entries are: $entries');

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final txId = entry.key;
        final items = entry.value;
        final head = items.first;


        final saleMode = head['sale_mode'] as String?;
        final saleStatus = head['sale_status'] as String?;

        final isReserved = saleMode == 'RESERVED';
        final isCompletedReserved =
            saleMode == 'RESERVED' && saleStatus == 'COMPLETED';

        return AppCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    _s(head['party_name'], isSale ? 'Customer' : 'Supplier'),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if(head['sale_mode'] == 'RESERVED')
                _statusBadge(head['sale_mode'] as String?),
                // const SizedBox(height: 8),
                // if(head['sale_mode'] == 'RESERVED')
                // _statusBadge(head['sale_status'] as String?)

              ],
            ),
            subtitle: title != 'Recent Purchases'
                ? Text(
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
                  final ok = await AppPinDialog.confirm(context);
                  if (!ok) return;

                  try {
                    await TransactionService.deleteTransaction(txId);
                    onRefresh();

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Transaction deleted successfully'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  } catch (e) {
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
              },
              itemBuilder: (_) {
                // 🚫 BLOCK EDIT FOR RESERVED SALES
                if (isReserved) {
                  return const [];
                }

                return const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ];
              },
            ),
            children: items.map((i) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _s(i['product_name']),
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    Text(title != 'Recent Purchases'
                      ?'Qty: ${_s(i['base_quantity'])} ${_s(i['sale_unit'])}  |  '
                      'Price: Rs ${_s(i['price'])}'
                      :'Qty: ${_s(i['quantity'])} ${_s(i['sale_unit'])}  |  '
                        'Price: Rs ${_s(i['price'])}',
                    ),
                    if (isSale)
                      Text(
                        'Container: ${_s(i['container_no'])}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textLight,
                        ),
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

Widget _statusBadge(String? status) {
  final s = (status ?? '').toUpperCase();

  late Color bg;
  late Color fg;
  late String label;

  switch (s) {
    case 'RESERVED':
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade800;
      label = 'RESERVED';
      break;
    case 'COMPLETED':
      bg = Colors.green.shade100;
      fg = Colors.green.shade800;
      label = 'COMPLETED';
      break;
    default:
      bg = Colors.grey.shade200;
      fg = Colors.grey.shade800;
      label = s.isEmpty ? 'UNKNOWN' : s;
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      "$label Transection",
      style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}
