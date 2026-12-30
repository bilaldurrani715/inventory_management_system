import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/core/animations/app_animations.dart';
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
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';


/* ========================= BREAKPOINTS ========================= */

const double kTabletWidth = 900;
const double kDesktopWidth = 1200;

class _CurrencyWrapper {
  String format(dynamic v) => CurrencyFormatter.format((v as num?)?.toDouble());
}

final _currency = _CurrencyWrapper();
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
  double _loadingProgress = 0.1;
  String _loadingStatus = 'Initializing dashboard...';
  Timer? _searchDebounce;

  int totalProducts = 0;
  double totalReceivable = 0;
  double totalPayable = 0;
  double totalStockValue = 0;
  double cashInHand = 0;
  double netProfit = 0;
  double grossProfit = 0;

  String _selectedFilter = 'This Month';
  DateTime? _startDate;
  DateTime? _endDate;

  double periodSales = 0;
  double periodPurchases = 0;
  double periodExpenses = 0;

  double todaysSales = 0;
  double todaysPurchases = 0;

  List<Map<String, dynamic>> recentSales = [];
  List<Map<String, dynamic>> recentPurchases = [];
  List<Map<String, dynamic>> dailySales = [];

  int _selectedTab = 0; // 0 = Sales, 1 = Purchases
  String _searchQuery = '';
  int? _activeBusinessId;
  int _searchRequestSeq = 0;
  String _userRole = 'SUPER_ADMIN';
  String businessName = 'Dashboard';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = now;
    _loadDashboard();

    // 🔥 Listen for sync completion to refresh dashboard data
    CloudSyncService().syncFinishedTrigger.addListener(_loadDashboard);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    CloudSyncService().syncFinishedTrigger.removeListener(_loadDashboard);
    super.dispose();
  }

  void _applyFilter(String filter) async {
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
    } else if (filter == 'This Year') {
      _startDate = DateTime(now.year, 1, 1);
      _endDate = now;
    } else if (filter == 'All Time') {
      _startDate = null;
      _endDate = null;
    } else if (filter == 'Custom') {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        initialDateRange: _startDate != null && _endDate != null
            ? DateTimeRange(start: _startDate!, end: _endDate!)
            : DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      );
      if (picked != null) {
        _startDate = picked.start;
        _endDate = picked.end;
      } else {
        return;
      }
    }

    setState(() {
      _selectedFilter = filter;
      loading = true;
    });

    await _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _loadingProgress = 0.15;
        _loadingStatus = 'Loading business settings...';
      });
    }
    final businessId = await UserDao.getActiveBusinessId();
    _activeBusinessId = businessId;

    if (mounted) {
      setState(() {
        _loadingProgress = 0.45;
        _loadingStatus = 'Calculating totals & stock...';
      });
    }
    final initResults = await Future.wait([
      InvoiceTemplateConfig.initialize(businessId),
      UserDao.getUserRole(),
      BusinessDao.getById(businessId),
      DashboardDao.cashInHand(businessId),
      DashboardDao.todaysSales(businessId),
      DashboardDao.todaysPurchases(businessId),
      DashboardDao.recentSales(businessId, searchQuery: _searchQuery),
      DashboardDao.recentPurchases(businessId, searchQuery: _searchQuery),
      DashboardDao.getDailySales(businessId, days: 7),
      DashboardDao.getBusinessStats(
        businessId,
        startDate: _startDate,
        endDate: _endDate,
      ),
    ]);

    if (mounted) {
      setState(() {
        _loadingProgress = 0.9;
        _loadingStatus = 'Preparing overview...';
      });
    }

    _userRole = initResults[1] as String;
    final b = initResults[2] as Map<String, dynamic>?;
    if (b != null && b['name'] != null) {
      businessName = b['name'].toString();
    } else {
      businessName = 'Dashboard';
    }

    cashInHand = initResults[3] as double;
    todaysSales = initResults[4] as double;
    todaysPurchases = initResults[5] as double;
    recentSales = initResults[6] as List<Map<String, dynamic>>;
    recentPurchases = initResults[7] as List<Map<String, dynamic>>;
    dailySales = initResults[8] as List<Map<String, dynamic>>;

    final stats = initResults[9] as Map<String, dynamic>;
    totalProducts = (stats['products'] as num?)?.toInt() ?? 0;
    totalReceivable = (stats['receivable'] as num?)?.toDouble() ?? 0.0;
    totalPayable = (stats['payable'] as num?)?.toDouble() ?? 0.0;
    totalStockValue = (stats['inventory_value'] as num?)?.toDouble() ?? 0.0;
    periodSales = (stats['sales'] as num?)?.toDouble() ?? 0.0;
    periodPurchases = (stats['purchases'] as num?)?.toDouble() ?? 0.0;
    periodExpenses = (stats['expenses'] as num?)?.toDouble() ?? 0.0;

    double cogs = (stats['cogs'] as num?)?.toDouble() ?? 0.0;
    double directSaleProfit = kAllowDirectSale
        ? ((stats['direct_sale_profit'] as num?)?.toDouble() ?? 0.0)
        : 0.0;
    grossProfit = (periodSales - cogs) + directSaleProfit;
    netProfit = grossProfit - periodExpenses;

    if (mounted) setState(() => loading = false);
  }

  void _onSearchChanged(String query) {
    _searchQuery = query;
    _searchDebounce?.cancel();
    final int reqSeq = ++_searchRequestSeq;
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final businessId = _activeBusinessId ?? await UserDao.getActiveBusinessId();
      _activeBusinessId ??= businessId;
      final activeTab = _selectedTab;
      if (activeTab == 0) {
        final sales = await DashboardDao.recentSales(
          businessId,
          searchQuery: query,
        );
        if (mounted && reqSeq == _searchRequestSeq && _selectedTab == activeTab) {
          setState(() => recentSales = sales);
        }
      } else {
        final purchases = await DashboardDao.recentPurchases(
          businessId,
          searchQuery: query,
        );
        if (mounted && reqSeq == _searchRequestSeq && _selectedTab == activeTab) {
          setState(() => recentPurchases = purchases);
        }
      }
    });
  }

  void _onTabChanged(int tab) async {
    if (_selectedTab == tab) return;
    setState(() => _selectedTab = tab);
    final int reqSeq = ++_searchRequestSeq;
    final businessId = _activeBusinessId ?? await UserDao.getActiveBusinessId();
    _activeBusinessId ??= businessId;
    if (tab == 0) {
      final sales = await DashboardDao.recentSales(
        businessId,
        searchQuery: _searchQuery,
      );
      if (mounted && reqSeq == _searchRequestSeq && _selectedTab == tab) {
        setState(() => recentSales = sales);
      }
    } else {
      final purchases = await DashboardDao.recentPurchases(
        businessId,
        searchQuery: _searchQuery,
      );
      if (mounted && reqSeq == _searchRequestSeq && _selectedTab == tab) {
        setState(() => recentPurchases = purchases);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (loading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < kTabletWidth;
            return Stack(
              children: [
                DashboardShimmerSkeleton(isMobile: isMobile),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(
                    child: Container(
                      width: 320,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _loadingStatus,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: _loadingProgress,
                              minHeight: 6,
                              backgroundColor: const Color(0xFFE8ECF8),
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(loc?.exitApp ?? 'Exit Application'),
            content: Text(loc?.exitAppConfirm ?? 'Are you sure you want to close the app?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(loc?.exit ?? 'Exit'),
              ),
            ],
          ),
        );
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: LayoutBuilder(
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

                        _PeriodSummaryCards(
                          periodLabel: _selectedFilter == 'This Month' ? (loc?.thisMonth ?? 'This Month') :
                                       _selectedFilter == 'Today' ? (loc?.today ?? 'Today') :
                                       _selectedFilter == 'This Week' ? (loc?.thisWeek ?? 'This Week') :
                                       _selectedFilter == 'This Year' ? (loc?.thisYear ?? 'This Year') :
                                       _selectedFilter == 'All Time' ? (loc?.allTime ?? 'All Time') :
                                       (loc?.custom ?? 'Custom'),
                          sales: periodSales,
                          purchases: periodPurchases,
                          expenses: periodExpenses,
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
                                onTap: () => _onTabChanged(0),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _TabButton(
                                title: loc?.purchases ?? 'Purchases',
                                isSelected: _selectedTab == 1,
                                onTap: () => _onTabChanged(1),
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
                          onChanged: _onSearchChanged,
                        ),
                        const SizedBox(height: 24),

                        _RecentSection(
                          title: _selectedTab == 0
                              ? (loc?.recentSales ?? 'Recent Sales')
                              : (loc?.recentPurchases ?? 'Recent Purchases'),
                          rows: _selectedTab == 0
                              ? recentSales
                              : recentPurchases,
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
    ),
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
                    'This Month',
                    'Today',
                    'This Week',
                    'This Year',
                    'All Time',
                    'Custom',
                  ].map<DropdownMenuItem<String>>((String value) {
                    String label;
                    if (value == 'This Month') {
                      label = loc?.thisMonth ?? 'This Month';
                    } else if (value == 'Today') {
                      label = loc?.today ?? 'Today';
                    } else if (value == 'This Week') {
                      label = loc?.thisWeek ?? 'This Week';
                    } else if (value == 'This Year') {
                      label = loc?.thisYear ?? 'This Year';
                    } else if (value == 'All Time') {
                      label = loc?.allTime ?? 'All Time';
                    } else {
                      label = loc?.custom ?? 'Custom';
                    }
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(label),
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
    final cards = <Widget>[
      _card(
        context,
        0,
        loc?.totalProducts ?? 'Total Products',
        widget.totalProducts,
        Icons.inventory_2,
        AppColors.primary,
        isCurrency: false,
      ),
      _card(
        context,
        1,
        loc?.receivable ?? 'Receivable',
        widget.receivable,
        Icons.arrow_downward,
        AppColors.success,
      ),
      _card(
        context,
        2,
        loc?.payable ?? 'Payable',
        widget.payable,
        Icons.arrow_upward,
        Theme.of(context).colorScheme.error,
      ),
      _card(
        context,
        3,
        loc?.stockValue ?? 'Stock Value',
        widget.stockValue,
        Icons.store,
        AppColors.textDark,
      ),
      _profitCard(
        context,
        4,
        loc?.grossProfit ?? 'Gross Profit',
        widget.grossProfit,
        widget.grossProfit >= 0
            ? AppColors.success
            : Theme.of(context).colorScheme.error,
      ),
      _profitCard(
        context,
        5,
        loc?.netProfit ?? 'Net Profit',
        widget.netProfit,
        widget.netProfit >= 0
            ? AppColors.success
            : Theme.of(context).colorScheme.error,
      ),
    ];

    if (widget.isMobile) {
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.1,
        children: cards,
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
      children: cards,
    );
  }

  Widget _card(
    BuildContext context,
    int index,
    String title,
    num value,
    IconData icon,
    Color accentColor, {
    bool isCurrency = true,
  }) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedEntranceCard(
      index: index,
      child: AppCard(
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
            AnimatedCounter(
              value: value,
              isCurrency: isCurrency,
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

  Widget _profitCard(
    BuildContext context,
    int index,
    String title,
    double value,
    Color accentColor,
  ) {
    final loc = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final icon = _showProfit ? Icons.visibility : Icons.visibility_off;

    return AnimatedEntranceCard(
      index: index,
      child: AppCard(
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
                        ? (loc?.hideProfit ?? 'Hide Profit')
                        : (InvoiceTemplateConfig.requirePasswordForProfit
                            ? (loc?.showProfitSecretRequired ??
                                'Show Profit (Secret Password required)')
                            : (loc?.showProfit ?? 'Show Profit')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedCounter(
                value: value,
                isCurrency: true,
                masked: !_showProfit,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ========================= PERIOD SUMMARY CARDS ========================= */

class _PeriodSummaryCards extends StatelessWidget {
  final String periodLabel;
  final double sales;
  final double purchases;
  final double expenses;
  final bool isMobile;

  const _PeriodSummaryCards({
    required this.periodLabel,
    required this.sales,
    required this.purchases,
    required this.expenses,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final salesTitle = '$periodLabel ${loc?.sales ?? 'Sales'}';
    final purchasesTitle = '$periodLabel ${loc?.purchases ?? 'Purchases'}';
    final expensesTitle = '$periodLabel ${loc?.expenses ?? 'Expenses'}';

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _miniCard(
                  context,
                  salesTitle,
                  sales,
                  AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniCard(
                  context,
                  purchasesTitle,
                  purchases,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _miniCard(
            context,
            expensesTitle,
            expenses,
            Colors.deepOrange,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _miniCard(
            context,
            salesTitle,
            sales,
            AppColors.success,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _miniCard(
            context,
            purchasesTitle,
            purchases,
            Theme.of(context).colorScheme.error,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _miniCard(
            context,
            expensesTitle,
            expenses,
            Colors.deepOrange,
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

    return AnimatedEntranceCard(
      index: 6,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.textLight),
            ),
            const SizedBox(height: 6),
            AnimatedCounter(
              value: value,
              isCurrency: true,
              style: textTheme.titleMedium?.copyWith(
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
    return AnimatedPressButton(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppAnimations.normalDuration,
          curve: AppAnimations.interactionCurve,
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
        final isReturn = (head['is_return'] as num?)?.toInt() == 1 ||
            (head['bill_no']?.toString().startsWith('RET-') ?? false);

        return AnimatedListItem(
          key: ValueKey('tx_$txId'),
          index: index,
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: CircleAvatar(
                backgroundColor: isReturn
                    ? Colors.deepOrange.withValues(alpha: 0.12)
                    : (isSale
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.1)
                        : Theme.of(
                            context,
                          ).colorScheme.error.withValues(alpha: 0.1)),
                child: Icon(
                  isReturn
                      ? Icons.replay_rounded
                      : (isSale ? Icons.shopping_bag : Icons.local_shipping),
                  color: isReturn
                      ? Colors.deepOrange
                      : (isSale
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.error),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        String name = _s(
                          head['party_name'],
                          isSale
                              ? (loc?.customer ?? 'Customer')
                              : (loc?.supplier ?? 'Supplier'),
                        );
                        if (head['customer_details'] != null && head['customer_details'].toString().trim().isNotEmpty) {
                          try {
                            final cd = (head['customer_details'] is Map)
                                ? head['customer_details']
                                : jsonDecode(head['customer_details'].toString());
                            if (cd['name'] != null && cd['name'].toString().trim().isNotEmpty) {
                              name = '${cd['name']} (Walk-in)';
                            }
                          } catch (_) {}
                        }
                        return Text(
                          name,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isReturn)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.deepOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        loc?.returnText ?? 'RETURN',
                        style: const TextStyle(
                          color: Colors.deepOrange,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else if (head['sale_mode'] == 'RESERVED')
                    _statusBadge(context, head['sale_mode'] as String?),
                ],
              ),
              subtitle: Text(
                '${isReturn ? (loc?.returnVoucher ?? 'Return Voucher') : (isSale ? (loc?.billNo ?? 'Bill No') : (loc?.batchNo ?? 'Batch No'))}: ${_s(head['bill_no'])}  •  ${loc?.total ?? 'Total'}: Rs ${_currency.format((head['total'] as num?) ?? 0)}\n${loc?.date ?? 'Date'}: ${_fdt(head['display_date'] ?? head['created_at'])}',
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
                    if (head['customer_details'] != null && head['customer_details'].toString().trim().isNotEmpty) {
                      try {
                        final cd = (head['customer_details'] is Map)
                            ? head['customer_details']
                            : jsonDecode(head['customer_details'].toString());
                        if (cd['name'] != null && cd['name'].toString().trim().isNotEmpty) {
                          party['name'] = cd['name'];
                        }
                        if (cd['phone'] != null && cd['phone'].toString().trim().isNotEmpty) {
                          party['phone'] = cd['phone'];
                        }
                        if (cd['address'] != null && cd['address'].toString().trim().isNotEmpty) {
                          party['address'] = cd['address'];
                        }
                      } catch (_) {}
                    }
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
                    if (head['customer_details'] != null && head['customer_details'].toString().trim().isNotEmpty) {
                      try {
                        final cd = (head['customer_details'] is Map)
                            ? head['customer_details']
                            : jsonDecode(head['customer_details'].toString());
                        if (cd['name'] != null && cd['name'].toString().trim().isNotEmpty) {
                          party['name'] = cd['name'];
                        }
                        if (cd['phone'] != null && cd['phone'].toString().trim().isNotEmpty) {
                          party['phone'] = cd['phone'];
                        }
                        if (cd['address'] != null && cd['address'].toString().trim().isNotEmpty) {
                          party['address'] = cd['address'];
                        }
                      } catch (_) {}
                    }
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
                          content: Text(
                            loc?.transactionDeleted ?? 'Transaction deleted successfully',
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
                    if (userRole != 'SALESMAN')
                      PopupMenuItem(value: 'edit', child: Text(loc?.edit ?? 'Edit')),
                    if (isSale)
                      PopupMenuItem(
                        value: 'share_pdf',
                        child: Text(loc?.sharePdf ?? 'Share PDF'),
                      ),
                    if (isSale)
                      PopupMenuItem(
                        value: 'share_wa',
                        child: Text(loc?.whatsAppText ?? 'WhatsApp Text'),
                      ),
                    if (userRole != 'SALESMAN')
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(loc?.delete ?? 'Delete'),
                      ),
                  ];
                },
              ),
              children: items.where((i) => i['item_id'] != null).map((i) {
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
                                    child: Text(
                                      loc?.converted ?? 'Converted',
                                      style: const TextStyle(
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
                            () {
                              final sQty = i['quantity'];
                              final bQty = i['base_quantity'];
                              final sUnit = (i['sale_unit']?.toString().trim().isNotEmpty == true)
                                  ? i['sale_unit'].toString().trim()
                                  : (i['base_unit']?.toString().trim() ?? '');
                              final bUnit = i['base_unit']?.toString().trim() ?? '';
                              final hasConv = (sQty != null && bQty != null && sQty != bQty && sUnit != bUnit && sUnit.isNotEmpty && bUnit.isNotEmpty);
                              final qtyLabel = loc?.qty ?? 'Qty';
                              final rateLabel = loc?.rate ?? 'Rate';
                              final qtyText = hasConv
                                  ? '$qtyLabel: ${_s(sQty)} $sUnit (${_s(bQty)} $bUnit)  •  $rateLabel: Rs ${_s(i['price'])}/$sUnit'
                                  : '$qtyLabel: ${_s(sQty ?? bQty)} ${sUnit.isNotEmpty ? sUnit : bUnit}  •  $rateLabel: Rs ${_s(i['price'])}';

                              return Text(
                                qtyText,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textLight),
                              );
                            }(),
                            if (isSale)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${loc?.containerNo ?? "Container"}: ${_s(i['container_no'])}',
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

Widget _statusBadge(BuildContext context, String? status) {
  final loc = AppLocalizations.of(context);
  final s = (status ?? '').toUpperCase();

  late Color bg;
  late Color fg;
  late String label;

  switch (s) {
    case 'RESERVED':
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade800;
      label = loc?.reserved ?? 'RESERVED';
      break;
    case 'COMPLETED':
      bg = Colors.green.shade100;
      fg = Colors.green.shade800;
      label = loc?.completed ?? 'COMPLETED';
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
