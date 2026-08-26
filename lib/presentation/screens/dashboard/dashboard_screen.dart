import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_secret_password_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/data/daos/dashboard_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/core/utils/whatsapp_helper.dart';

import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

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
  double netProfit = 0;
  double grossProfit = 0;

  String _selectedFilter = 'All Time';
  DateTime? _startDate;
  DateTime? _endDate;

  double todaysSales = 0;
  double todaysPurchases = 0;

  List<Map<String, dynamic>> recentSales = [];
  List<Map<String, dynamic>> recentPurchases = [];
  List<Map<String, dynamic>> dailySales = [];

  int _selectedTab = 0; // 0 = Sales, 1 = Purchases
  String _searchQuery = '';
  String _userRole = 'SUPER_ADMIN';
  String businessName = 'Dashboard';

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

  void _applyFilter(String filter) async {
    setState(() {
      _selectedFilter = filter;
      final now = DateTime.now();
      if (filter == 'Today') {
        _startDate = DateTime(now.year, now.month, now.day);
        _endDate = _startDate;
      } else if (filter == 'This Week') {
        _startDate = now.subtract(Duration(days: now.weekday - 1));
        _endDate = now;
      } else if (filter == 'This Month') {
        _startDate = DateTime(now.year, now.month, 1);
        _endDate = now;
      } else if (filter == 'All Time') {
        _startDate = null;
        _endDate = null;
      }
      loading = true;
    });

    if (filter == 'Custom') {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
      );
      if (picked != null) {
        setState(() {
          _startDate = picked.start;
          _endDate = picked.end;
        });
      } else {
        // Cancelled custom date picker, revert to All Time
        setState(() {
          _selectedFilter = 'All Time';
          _startDate = null;
          _endDate = null;
        });
      }
    }

    await _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    final businessId = await UserDao.getActiveBusinessId();
    await InvoiceTemplateConfig.initialize(businessId);
    _userRole = await UserDao.getUserRole();

    final b = await BusinessDao.getById(businessId);
    if (b != null && b['name'] != null) {
      businessName = b['name'].toString();
    } else {
      businessName = 'Dashboard';
    }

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

    final stats = await DashboardDao.getBusinessStats(
      businessId,
      startDate: _startDate,
      endDate: _endDate,
    );
    double totalSales = (stats['sales'] as num?)?.toDouble() ?? 0.0;
    double totalPurch = (stats['purchases'] as num?)?.toDouble() ?? 0.0;
    double totalExp = (stats['expenses'] as num?)?.toDouble() ?? 0.0;

    double cogs = (stats['cogs'] as num?)?.toDouble() ?? 0.0;
    grossProfit = totalSales - cogs;
    netProfit = grossProfit - totalExp;

    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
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
                  title: Text(
                    loc?.dashboard ?? 'Dashboard',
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
                    if (idx == 1) Navigator.pushReplacementNamed(context, AppRoutes.products);
                    if (idx == 2) Navigator.pushReplacementNamed(context, AppRoutes.expenses);
                    if (idx == 3) Navigator.pushReplacementNamed(context, AppRoutes.transaction);
                    if (idx == 4) Navigator.pushReplacementNamed(context, AppRoutes.settings);
                  },
                  items: [
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.dashboard),
                      label: loc?.home ?? 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.inventory_2),
                      label: loc?.items ?? 'Items',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.account_balance_wallet),
                      label: loc?.expenses ?? 'Expenses',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.add_box),
                      label: loc?.newTxt ?? 'New',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.settings),
                      label: loc?.settings ?? 'Settings',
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
                        _Header(
                          businessName: businessName,
                          selectedFilter: _selectedFilter,
                          onFilterChanged: _applyFilter,
                        ),
                        const SizedBox(height: 24),

                        _StatsGrid(
                          totalProducts: totalProducts,
                          receivable: totalReceivable,
                          payable: totalPayable,
                          stockValue: totalStockValue,
                          cashInHand: cashInHand,
                          grossProfit: grossProfit,
                          netProfit: netProfit,
                          isMobile: width < 600,
                        ),

                        // const SizedBox(height: 24),
                        //
                        // _SalesChartSection(
                        //   data: dailySales,
                        //   isMobile: width < 600,
                        // ),
                        const SizedBox(height: 24),

                        _DailyStats(
                          sales: todaysSales,
                          purchases: todaysPurchases,
                          isMobile: width < 600,
                        ),

                        const SizedBox(height: 32),

                        _SectionHeader(
                          title: loc?.quickActions ?? 'Quick Actions',
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _TabButton(
                                title: loc?.sales ?? 'Sales',
                                isSelected: _selectedTab == 0,
                                onTap: () => setState(() => _selectedTab = 0),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _TabButton(
                                title: loc?.purchases ?? 'Purchases',
                                isSelected: _selectedTab == 1,
                                onTap: () => setState(() => _selectedTab = 1),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          decoration: InputDecoration(
                            hintText: loc?.searchParty ?? 'Search Party...',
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
                              ? (loc?.recentSales ?? 'Recent Sales')
                              : (loc?.recentPurchases ?? 'Recent Purchases'),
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
                          userRole: _userRole,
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
  final String businessName;
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;

  const _Header({
    required this.businessName,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final loc = AppLocalizations.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              businessName.isNotEmpty ? businessName : (loc?.dashboard ?? 'Dashboard'),
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              loc?.businessOverview ?? 'Business overview',
              style: textTheme.bodyMedium,
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedFilter,
              icon: const Icon(Icons.calendar_today, size: 16),
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  onFilterChanged(newValue);
                }
              },
              items:
                  <String>[
                    'All Time',
                    'Today',
                    'This Week',
                    'This Month',
                    'Custom',
                  ].map<DropdownMenuItem<String>>((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(
                          value == 'All Time' ? (loc?.allTime ?? value) :
                          value == 'Today' ? (loc?.today ?? value) :
                          value == 'This Week' ? (loc?.thisWeek ?? value) :
                          value == 'This Month' ? (loc?.thisMonth ?? value) :
                          (loc?.custom ?? value)
                        ),
                      ),
                    );
                  }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

/* ========================= STATS GRID ========================= */

class _StatsGrid extends StatefulWidget {
  final int totalProducts;
  final double receivable;
  final double payable;
  final double stockValue;
  final double cashInHand;
  final double grossProfit;
  final double netProfit;
  final bool isMobile;

  const _StatsGrid({
    required this.totalProducts,
    required this.receivable,
    required this.payable,
    required this.stockValue,
    required this.cashInHand,
    required this.grossProfit,
    required this.netProfit,
    required this.isMobile,
  });

  @override
  State<_StatsGrid> createState() => _StatsGridState();
}

class _StatsGridState extends State<_StatsGrid> {
  bool _showProfit = !InvoiceTemplateConfig.requirePasswordForProfit;

  Future<void> _toggleProfitVisibility() async {
    if (!InvoiceTemplateConfig.requirePasswordForProfit) {
      setState(() => _showProfit = !_showProfit);
      return;
    }
    if (_showProfit) {
      setState(() => _showProfit = false);
    } else {
      final ok = await AppSecretPasswordDialog.confirm(context);
      if (ok && mounted) {
        setState(() => _showProfit = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (widget.isMobile) {
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.1,
        children: [
          _card(
            context,
            loc?.totalProducts ?? 'Total Products',
            '${widget.totalProducts}',
            Icons.inventory_2,
            AppColors.primary,
          ),
          _card(
            context,
            loc?.receivable ?? 'Receivable',
            'Rs ${_currency.format(widget.receivable)}',
            Icons.arrow_downward,
            AppColors.success,
          ),
          _card(
            context,
            loc?.payable ?? 'Payable',
            'Rs ${_currency.format(widget.payable)}',
            Icons.arrow_upward,
            Theme.of(context).colorScheme.error,
          ),
          _card(
            context,
            loc?.stockValue ?? 'Stock Value',
            'Rs ${_currency.format(widget.stockValue)}',
            Icons.store,
            AppColors.textDark,
          ),
          _profitCard(
            context,
            loc?.grossProfit ?? 'Gross Profit',
            widget.grossProfit,
            widget.grossProfit >= 0
                ? AppColors.success
                : Theme.of(context).colorScheme.error,
          ),
          _profitCard(
            context,
            loc?.netProfit ?? 'Net Profit',
            widget.netProfit,
            widget.netProfit >= 0
                ? AppColors.success
                : Theme.of(context).colorScheme.error,
          ),
        ],
      );
    }

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.7,
      ),
      children: [
        _card(
          context,
          loc?.totalProducts ?? 'Total Products',
          '${widget.totalProducts}',
          Icons.inventory_2,
          AppColors.primary,
        ),
        _card(
          context,
          loc?.receivable ?? 'Receivable',
          'Rs ${_currency.format(widget.receivable)}',
          Icons.arrow_downward,
          AppColors.success,
        ),
        _card(
          context,
          loc?.payable ?? 'Payable',
          'Rs ${_currency.format(widget.payable)}',
          Icons.arrow_upward,
          Theme.of(context).colorScheme.error,
        ),
        _card(
          context,
          loc?.stockValue ?? 'Stock Value',
          'Rs ${_currency.format(widget.stockValue)}',
          Icons.store,
          AppColors.textDark,
        ),
        _profitCard(
          context,
          loc?.grossProfit ?? 'Gross Profit',
          widget.grossProfit,
          widget.grossProfit >= 0
              ? AppColors.success
              : Theme.of(context).colorScheme.error,
        ),
        _profitCard(
          context,
          loc?.netProfit ?? 'Net Profit',
          widget.netProfit,
          widget.netProfit >= 0
              ? AppColors.success
              : Theme.of(context).colorScheme.error,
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
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textLight,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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

  Widget _profitCard(
    BuildContext context,
    String title,
    double value,
    Color accentColor,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final displayValue = _showProfit
        ? 'Rs ${_currency.format(value.abs())}'
        : 'Rs ****';
    final icon = _showProfit ? Icons.visibility : Icons.visibility_off;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _toggleProfitVisibility,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textLight,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    icon,
                    color: accentColor,
                    size: 20,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _toggleProfitVisibility,
                  tooltip: _showProfit
                      ? 'Hide Profit'
                      : (InvoiceTemplateConfig.requirePasswordForProfit
                          ? 'Show Profit (Secret Password required)'
                          : 'Show Profit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              displayValue,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: accentColor,
              ),
            ),
          ],
        ),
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
    final loc = AppLocalizations.of(context);
    if (isMobile) {
      return Row(
        children: [
          Expanded(
            child: _miniCard(
              context,
              loc?.todaySales ?? 'Today Sales',
              sales,
              AppColors.success,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _miniCard(
              context,
              loc?.todayPurchases ?? 'Today Purchases',
              purchases,
              Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _miniCard(
            context,
            loc?.todaySales ?? 'Today Sales',
            sales,
            AppColors.success,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _miniCard(
            context,
            loc?.todayPurchases ?? 'Today Purchases',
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
  final String userRole;

  const _RecentSection({
    required this.title,
    required this.rows,
    required this.onRefresh,
    required this.isSale,
    required this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        rows.isEmpty
            ? Center(child: Text(loc?.noRecords ?? 'No records'))
            : _ExpandableTxList(
                title: title,
                rows: rows,
                onRefresh: onRefresh,
                isSale: isSale,
                userRole: userRole,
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
  final String userRole;

  const _ExpandableTxList({
    required this.rows,
    required this.onRefresh,
    required this.isSale,
    required this.title,
    required this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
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
                      _s(
                        head['party_name'],
                        isSale
                            ? (loc?.customer ?? 'Customer')
                            : (loc?.supplier ?? 'Supplier'),
                      ),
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

                  if (v == 'share_pdf') {
                    final party = {
                      'id': head['party_id'],
                      'name': head['party_name'],
                      'phone': head['party_phone'],
                      'address': head['party_address'],
                      'balance': head['party_balance'],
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

                  if (v == 'share_wa') {
                    final party = {
                      'id': head['party_id'],
                      'name': head['party_name'],
                      'phone': head['party_phone'],
                      'address': head['party_address'],
                      'balance': head['party_balance'],
                    };
                    final invoice = head;
                    final itemsForPdf = await TransactionDao.fetchBillItems(
                      txId,
                    );

                    await WhatsAppHelper.shareInvoiceSummary(
                      invoice: invoice,
                      items: itemsForPdf,
                      party: party,
                    );
                  }

                  if (v == 'delete') {
                    if (!context.mounted) return;
                    if (!await AppSecretPasswordDialog.confirm(context)) return;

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
                      const PopupMenuItem(
                        value: 'share_pdf',
                        child: Text('Share PDF'),
                      ),
                    if (isSale)
                      const PopupMenuItem(
                        value: 'share_wa',
                        child: Text('WhatsApp Text'),
                      ),
                    if (userRole != 'SALESMAN')
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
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
      label,
      style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
    ),
  );
}
