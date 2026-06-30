import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_password_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/data/daos/dashboard_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

/* ========================= BREAKPOINTS ========================= */

const double kTabletWidth = 900;
const double kDesktopWidth = 1200;

final NumberFormat _currency = NumberFormat.decimalPattern('en_PK');
final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy • hh:mm a');

String _fdt(dynamic v) {
  if (v == null) return '-';
  try {
    final dt = DateTime.parse(v.toString());
    return _dateTimeFormat.format(dt);
  } catch (e) {
    return v.toString();
  }
}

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
  List<Map<String, dynamic>> dailySales = [];

  int _selectedTab = 0; // 0 = Sales, 1 = Purchases
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadDashboard();

    // 🔥 Listen for sync completion to refresh dashboard data
    CloudSyncService().syncFinishedTrigger.addListener(_loadDashboard);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadDashboard);
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    final businessId = await UserDao.getActiveBusinessId();

    totalProducts = await DashboardDao.totalProducts(businessId);
    totalReceivable = await DashboardDao.totalReceivable(businessId);
    totalPayable = await DashboardDao.totalPayable(businessId);
    totalStockValue = await DashboardDao.totalStockValue(businessId);
    cashInHand = await DashboardDao.cashInHand(businessId);

    todaysSales = await DashboardDao.todaysSales(businessId);
    todaysPurchases = await DashboardDao.todaysPurchases(businessId);

    recentSales = await DashboardDao.recentSales(businessId);
    recentPurchases = await DashboardDao.recentPurchases(businessId);
    dailySales = await DashboardDao.getDailySales(businessId, days: 7);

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
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text(
                    'Dashboard',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.dashboard),
          bottomNavigationBar: showSidebar
              ? null
              : BottomNavigationBar(
                  currentIndex: 0,
                  type: BottomNavigationBarType.fixed,
                  selectedItemColor: AppColors.primary,
                  unselectedItemColor: Colors.grey,
                  onTap: (idx) {
                    if (idx == 1) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.products,
                      );
                    }
                    if (idx == 2) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.transaction,
                      );
                    }
                    if (idx == 3) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.settings,
                      );
                    }
                  },
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.dashboard),
                      label: 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.inventory_2),
                      label: 'Items',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.add_box),
                      label: 'New',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.settings),
                      label: 'Settings',
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.dashboard),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: RefreshIndicator(
                    onRefresh: _loadDashboard,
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
                          isMobile: width < 600,
                        ),

                        const SizedBox(height: 24),

                        _SalesChartSection(
                          data: dailySales,
                          isMobile: width < 600,
                        ),

                        const SizedBox(height: 24),

                        _DailyStats(
                          sales: todaysSales,
                          purchases: todaysPurchases,
                          isMobile: width < 600,
                        ),

                        const SizedBox(height: 32),

                        const _SectionHeader(title: 'Quick Actions'),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _TabButton(
                                title: 'Sales',
                                isSelected: _selectedTab == 0,
                                onTap: () => setState(() => _selectedTab = 0),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _TabButton(
                                title: 'Purchases',
                                isSelected: _selectedTab == 1,
                                onTap: () => setState(() => _selectedTab = 1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          decoration: InputDecoration(
                            hintText: 'Search Party...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          onChanged: (v) => setState(() => _searchQuery = v),
                        ),
                        const SizedBox(height: 24),

                        _RecentSection(
                          title: _selectedTab == 0
                              ? 'Recent Sales'
                              : 'Recent Purchases',
                          rows:
                              (_selectedTab == 0
                                      ? recentSales
                                      : recentPurchases)
                                  .where(
                                    (r) => _s(r['party_name'])
                                        .toLowerCase()
                                        .contains(_searchQuery.toLowerCase()),
                                  )
                                  .toList(),
                          onRefresh: _loadDashboard,
                          isSale: _selectedTab == 0,
                        ),
                      ],
                    ),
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

/* ========================= SECTION HEADER ========================= */

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
  final bool isMobile;

  const _StatsGrid({
    required this.totalProducts,
    required this.receivable,
    required this.payable,
    required this.stockValue,
    required this.cashInHand,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    if (isMobile) {
      return Column(
        children: [
          _card(
            context,
            'Products',
            '$totalProducts',
            Icons.inventory_2,
            AppColors.primary,
          ),
          const SizedBox(height: 16),
          _card(
            context,
            'Receivable',
            'Rs ${_currency.format(receivable)}',
            Icons.arrow_downward,
            AppColors.success,
          ),
          const SizedBox(height: 16),
          _card(
            context,
            'Payable',
            'Rs ${_currency.format(payable)}',
            Icons.arrow_upward,
            Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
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
  final bool isMobile;

  const _DailyStats({
    required this.sales,
    required this.purchases,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    if (isMobile) {
      return Column(
        children: [
          _miniCard(context, 'Today Sales', sales, AppColors.success),
          const SizedBox(height: 12),
          _miniCard(
            context,
            'Today Purchases',
            purchases,
            Theme.of(context).colorScheme.error,
          ),
        ],
      );
    }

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

/* ========================= TABS ========================= */

class _TabButton extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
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

        final isReserved = saleMode == 'RESERVED';

        return AppCard(
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: CircleAvatar(
                backgroundColor: isSale
                    ? Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.1)
                    : Theme.of(
                        context,
                      ).colorScheme.error.withValues(alpha: 0.1),
                child: Icon(
                  isSale ? Icons.shopping_bag : Icons.local_shipping,
                  color: isSale
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
              ),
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
                  if (head['sale_mode'] == 'RESERVED')
                    _statusBadge(head['sale_mode'] as String?),
                ],
              ),
              subtitle: Text(
                '${isSale ? 'Bill No' : 'Batch No'}: ${_s(head['bill_no'])}  •  Total: Rs ${_currency.format((head['total'] as num?) ?? 0)}\nDate: ${_fdt(head['display_date'] ?? head['created_at'])}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textLight,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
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

                  if (v == 'share') {
                    final party = {
                      'id': head['party_id'],
                      'name': head['party_name'],
                    };
                    final invoice = head;
                    final itemsForPdf = await TransactionDao.fetchBillItems(
                      txId,
                    );

                    await PdfService.generateInvoicePdf(
                      party: party,
                      invoice: {
                        ...invoice,
                        'payment_date':
                            invoice['payment_date'] ?? invoice['display_date'],
                      },
                      items: itemsForPdf,
                      share: true,
                    );
                  }

                  if (v == 'delete') {
                    if (!context.mounted) return;
                    if (!await AppPasswordDialog.confirm(context)) return;

                    try {
                      await TransactionService.deleteTransaction(txId);
                      onRefresh();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                            'Transaction deleted successfully',
                          ),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    } catch (e) {
                      if (!context.mounted) return;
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
                  if (isReserved) {
                    return const [];
                  }

                  return [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (isSale)
                      const PopupMenuItem(value: 'share', child: Text('Share')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ];
                },
              ),
              children: items.map((i) {
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 56),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _s(i['product_name']),
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (((i['quantity'] as num?) ?? 0) !=
                                    ((i['base_quantity'] as num?) ?? 0)) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: Colors.blue.shade200,
                                      ),
                                    ),
                                    child: const Text(
                                      'Converted',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Colors.blue,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Qty: ${_s(i['base_quantity'])} ${_s(i['base_unit'])}  •  Rate: Rs ${_s(i['price'])}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.textLight),
                            ),
                            if (isSale)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'Container: ${_s(i['container_no'])}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Colors.blueGrey,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        'Rs ${_currency.format(((i['quantity'] as num?) ?? 0) * ((i['price'] as num?) ?? 0))}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ),
                );
              }).toList(),
            ),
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

/* ========================= SALES CHART SECTION ========================= */

class _SalesChartSection extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final bool isMobile;

  const _SalesChartSection({required this.data, required this.isMobile});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(title: 'Sales Trends (Last 7 Days)'),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 24, 24, 16),
          child: SizedBox(
            height: isMobile ? 220 : 300,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= data.length) {
                          return const SizedBox.shrink();
                        }

                        final dateStr = data[index]['date'].toString();
                        final dt = DateTime.parse(dateStr);

                        // Show fewer labels on mobile
                        if (isMobile && index % 2 != 0) {
                          return const SizedBox.shrink();
                        }

                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            DateFormat('dd/MM').format(dt),
                            style: TextStyle(
                              color: AppColors.textLight,
                              fontSize: isMobile ? 10 : 12,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: isMobile ? 40 : 60,
                      getTitlesWidget: (value, meta) {
                        if (value == meta.max || value == meta.min) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          NumberFormat.compact().format(value),
                          style: TextStyle(
                            color: AppColors.textLight,
                            fontSize: isMobile ? 10 : 12,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: data.asMap().entries.map((e) {
                      return FlSpot(
                        e.key.toDouble(),
                        (e.value['total'] as num).toDouble(),
                      );
                    }).toList(),
                    isCurved: true,
                    color: AppColors.primary,
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: !isMobile),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.primary.withValues(alpha: 0.1),
                    ),
                  ),
                ],
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primary,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        return LineTooltipItem(
                          'Rs ${NumberFormat.decimalPattern().format(spot.y)}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
