import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/investor_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

class InvestorReportScreen extends StatefulWidget {
  final int? initialInvestorId;

  const InvestorReportScreen({super.key, this.initialInvestorId});

  @override
  State<InvestorReportScreen> createState() => _InvestorReportScreenState();
}

enum DateFilterType { all, today, week, fifteenDays, monthly, custom }

class _InvestorReportScreenState extends State<InvestorReportScreen>
    with SingleTickerProviderStateMixin {
  AppLocalizations? get loc => AppLocalizations.of(context);
  late TabController _tabController;

  List<Map<String, dynamic>> _investors = [];
  int? _selectedInvestorId;
  Map<String, dynamic>? _selectedInvestor;

  DateFilterType _selectedFilter = DateFilterType.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _productBreakdown = [];

  bool _isLoading = true;
  bool _isReportLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadInitialData();
    CloudSyncService().syncFinishedTrigger.addListener(_onSyncFinished);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_onSyncFinished);
    _tabController.dispose();
    super.dispose();
  }

  void _onSyncFinished() {
    if (mounted) {
      _loadInitialData();
    }
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    final businessId = await UserDao.getActiveBusinessId();
    final list = await InvestorDao.getAll(businessId);

    int? activeId = _selectedInvestorId ?? widget.initialInvestorId;
    if (activeId == null && list.isNotEmpty) {
      activeId = list.first['id'] as int;
    }

    setState(() {
      _investors = list;
      _selectedInvestorId = activeId;
      _selectedInvestor = list.firstWhere(
        (inv) => inv['id'] == activeId,
        orElse: () => list.isNotEmpty ? list.first : {},
      );
      _isLoading = false;
    });

    if (_selectedInvestorId != null) {
      await _fetchReportData();
    }
  }

  (DateTime?, DateTime?) _getDateRange() {
    final now = DateTime.now();
    switch (_selectedFilter) {
      case DateFilterType.today:
        final start = DateTime(now.year, now.month, now.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end);
      case DateFilterType.week:
        final start = now.subtract(const Duration(days: 7));
        return (start, now);
      case DateFilterType.fifteenDays:
        final start = now.subtract(const Duration(days: 15));
        return (start, now);
      case DateFilterType.monthly:
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        return (start, now);
      case DateFilterType.custom:
        return (_customStartDate, _customEndDate);
      case DateFilterType.all:
        return (null, null);
    }
  }

  String _getDateRangeLabel() {
    final (start, end) = _getDateRange();
    final format = DateFormat('dd-MM-yyyy');
    switch (_selectedFilter) {
      case DateFilterType.today:
        return '${loc?.today ?? 'Today'} (${format.format(DateTime.now())})';
      case DateFilterType.week:
        return loc?.last7Days ?? 'Last 7 Days';
      case DateFilterType.fifteenDays:
        return loc?.last15Days ?? 'Last 15 Days';
      case DateFilterType.monthly:
        return '${loc?.thisMonth ?? 'This Month'} (${DateFormat('MMMM yyyy').format(DateTime.now())})';
      case DateFilterType.custom:
        if (start != null && end != null) {
          return '${format.format(start)} to ${format.format(end)}';
        }
        return loc?.customRange ?? 'Custom Range';
      case DateFilterType.all:
        return loc?.allTime ?? 'All Time';
    }
  }

  Future<void> _fetchReportData() async {
    if (_selectedInvestorId == null) return;
    setState(() => _isReportLoading = true);

    final (start, end) = _getDateRange();

    final summaryData = await InvestorDao.getInvestorSummary(
      _selectedInvestorId!,
      startDate: start,
      endDate: end,
    );
    final txs = await InvestorDao.getInvestorTransactions(
      _selectedInvestorId!,
      startDate: start,
      endDate: end,
    );
    final products = await InvestorDao.getInvestorProductBreakdown(
      _selectedInvestorId!,
      startDate: start,
      endDate: end,
    );

    setState(() {
      _summary = summaryData;
      _transactions = txs;
      _productBreakdown = products;
      _isReportLoading = false;
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: _customStartDate ?? now.subtract(const Duration(days: 30)),
        end: _customEndDate ?? now,
      ),
    );

    if (picked != null) {
      setState(() {
        _selectedFilter = DateFilterType.custom;
        _customStartDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
          0,
          0,
          0,
        );
        _customEndDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
      });
      _fetchReportData();
    }
  }

  Future<void> _generatePdf({bool share = false}) async {
    if (_selectedInvestor == null) return;
    await PdfService.generateInvestorReportPdf(
      context: context,
      investor: _selectedInvestor!,
      summary: _summary,
      transactions: _transactions,
      products: _productBreakdown,
      dateRangeLabel: _getDateRangeLabel(),
      share: share,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 900;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(loc?.investorReport ?? 'Investor Report'),
                  centerTitle: true,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  elevation: 0,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.picture_as_pdf),
                      tooltip: loc?.downloadPdf ?? 'Download PDF',
                      onPressed: () => _generatePdf(share: false),
                    ),
                    IconButton(
                      icon: const Icon(Icons.share),
                      tooltip: loc?.shareReport ?? 'Share Report',
                      onPressed: () => _generatePdf(share: true),
                    ),
                  ],
                ),
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.reports),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.reports),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _investors.isEmpty
                        ? _buildNoInvestorsView()
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTopHeader(showSidebar),
                                const SizedBox(height: 16),
                                _buildInvestorAndFilterSection(),
                                const SizedBox(height: 20),
                                _buildSummaryCards(),
                                const SizedBox(height: 24),
                                _buildTabsAndContent(),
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

  Widget _buildNoInvestorsView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_off_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            loc?.noInvestorsFound ?? 'No Investors Found',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            loc?.addInvestorsInInvestorsSection ?? 'Add investors in the Investors section to view their financial reports.',
            style: const TextStyle(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.investors),
            icon: const Icon(Icons.add),
            label: Text(loc?.goToInvestors ?? 'Go to Investors'),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(bool showSidebar) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc?.investorFinancialStockReport ?? 'Investor Financial & Stock Report',
              style: TextStyle(
                fontSize: showSidebar ? 24 : 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              loc?.detailedInvestmentProfitPayoutAnalysis ?? 'Detailed investment, profit, payout, and product analysis',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
        Row(
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1E293B),
                side: BorderSide(color: Colors.grey.shade300),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => _generatePdf(share: false),
              icon: const Icon(Icons.picture_as_pdf, color: Colors.red, size: 18),
              label: Text(loc?.pdfPreview ?? 'PDF Preview'),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1152D4),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => _generatePdf(share: true),
              icon: const Icon(Icons.share, size: 18),
              label: Text(loc?.shareReport ?? 'Share Report'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInvestorAndFilterSection() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Investor Dropdown
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    initialValue: _selectedInvestorId,
                    decoration: InputDecoration(
                      labelText: loc?.selectInvestor ?? 'Select Investor',
                      prefixIcon: const Icon(Icons.person, color: Color(0xFF1152D4)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: _investors.map((inv) {
                      return DropdownMenuItem<int>(
                        value: inv['id'] as int,
                        child: Text(
                          '${inv['name']} ${inv['phone'] != null && inv['phone'].isNotEmpty ? '(${inv['phone']})' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      );
                    }).toList(),
                    onChanged: (id) {
                      if (id != null) {
                        setState(() {
                          _selectedInvestorId = id;
                          _selectedInvestor = _investors.firstWhere((inv) => inv['id'] == id);
                        });
                        _fetchReportData();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Date Filters
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  loc?.datePeriodColon ?? 'Date Period:',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                    fontSize: 13,
                  ),
                ),
                _buildFilterChip(loc?.allTime ?? 'All Time', DateFilterType.all),
                _buildFilterChip(loc?.today ?? 'Today', DateFilterType.today),
                _buildFilterChip(loc?.last7Days ?? 'Last 7 Days', DateFilterType.week),
                _buildFilterChip(loc?.last15Days ?? 'Last 15 Days', DateFilterType.fifteenDays),
                _buildFilterChip(loc?.thisMonth ?? 'This Month', DateFilterType.monthly),
                ActionChip(
                  avatar: Icon(
                    Icons.date_range,
                    size: 16,
                    color: _selectedFilter == DateFilterType.custom
                        ? Colors.white
                        : const Color(0xFF1152D4),
                  ),
                  label: Text(
                    _selectedFilter == DateFilterType.custom && _customStartDate != null
                        ? '${DateFormat('dd/MM').format(_customStartDate!)} - ${DateFormat('dd/MM').format(_customEndDate!)}'
                        : (loc?.customRange ?? 'Custom Range'),
                  ),
                  backgroundColor: _selectedFilter == DateFilterType.custom
                      ? const Color(0xFF1152D4)
                      : Colors.grey.shade100,
                  labelStyle: TextStyle(
                    color: _selectedFilter == DateFilterType.custom
                        ? Colors.white
                        : Colors.black87,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  onPressed: _pickCustomDateRange,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, DateFilterType filter) {
    final isSelected = _selectedFilter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: const Color(0xFF1152D4),
      backgroundColor: Colors.grey.shade100,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        fontSize: 12,
      ),
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedFilter = filter);
          _fetchReportData();
        }
      },
    );
  }

  Widget _buildSummaryCards() {
    if (_isReportLoading) {
      return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    }

    final totalInvested = (_summary['total_invested'] as num?)?.toDouble() ?? 0.0;
    final totalProfit = (_summary['total_profit'] as num?)?.toDouble() ?? 0.0;
    final totalWithdrawal = (_summary['total_withdrawal'] as num?)?.toDouble() ?? 0.0;
    final currentBalance = (_summary['closing_balance'] ?? _summary['net_balance'] ?? _summary['current_balance'] as num?)?.toDouble() ?? 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 700;
        return GridView.count(
          crossAxisCount: isMobile ? 2 : 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: isMobile ? 1.4 : 1.7,
          children: [
            _buildMetricCard(
              title: loc?.totalInvested ?? 'Total Invested',
              value: 'Rs. ${CurrencyFormatter.format(totalInvested)}',
              icon: Icons.account_balance_wallet_outlined,
              color: const Color(0xFF2563EB),
              bgColor: const Color(0xFFEFF6FF),
            ),
            _buildMetricCard(
              title: loc?.totalProfit ?? 'Total Profit',
              value: 'Rs. ${CurrencyFormatter.format(totalProfit)}',
              icon: Icons.trending_up,
              color: const Color(0xFF16A34A),
              bgColor: const Color(0xFFF0FDF4),
            ),
            _buildMetricCard(
              title: loc?.paybackWithdrawn ?? 'Payback / Withdrawn',
              value: 'Rs. ${CurrencyFormatter.format(totalWithdrawal)}',
              icon: Icons.call_made,
              color: const Color(0xFFEA580C),
              bgColor: const Color(0xFFFFF7ED),
            ),
            _buildMetricCard(
              title: loc?.currentNetTotal ?? 'Current Net Total',
              value: 'Rs. ${CurrencyFormatter.format(currentBalance)}',
              icon: Icons.savings_outlined,
              color: currentBalance >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
              bgColor: currentBalance >= 0 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabsAndContent() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1152D4),
            unselectedLabelColor: Colors.grey.shade600,
            indicatorColor: const Color(0xFF1152D4),
            tabs: [
              Tab(
                icon: const Icon(Icons.history, size: 20),
                text: '${loc?.dateWiseHistory ?? 'Date-wise History'} (${_transactions.length})',
              ),
              Tab(
                icon: const Icon(Icons.inventory_2_outlined, size: 20),
                text: '${loc?.productBreakdown ?? 'Product Breakdown'} (${_productBreakdown.length})',
              ),
            ],
          ),
          SizedBox(
            height: 480,
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTransactionsTab(),
                _buildProductsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsTab() {
    if (_transactions.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(loc?.noTransactionsInThisPeriod ?? 'No transactions in this period', style: const TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _transactions.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final tx = _transactions[i];
        final rawType = tx['type']?.toString().toUpperCase() ?? 'DEPOSIT';
        final isPositive = rawType == 'DEPOSIT' || rawType == 'PROFIT';
        final displayType = rawType == 'DEPOSIT'
            ? (loc?.depositUpper ?? 'DEPOSIT')
            : rawType == 'WITHDRAWAL'
                ? (loc?.withdrawalUpper ?? 'WITHDRAWAL')
                : rawType == 'PROFIT'
                    ? (loc?.profitUpper ?? 'PROFIT')
                    : rawType;
        final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
        final rawDate = tx['transaction_date']?.toString() ?? tx['created_at']?.toString() ?? '';
        final runningBal = (tx['running_balance'] as num?)?.toDouble() ?? 0.0;

        String dateStr = rawDate;
        if (rawDate.isNotEmpty) {
          try {
            dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(rawDate).toLocal());
          } catch (_) {}
        }

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: CircleAvatar(
            backgroundColor: isPositive ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
            child: Icon(
              isPositive ? Icons.arrow_downward : Icons.arrow_upward,
              color: isPositive ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
              size: 20,
            ),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isPositive ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  displayType,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isPositive ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tx['note'] != null && tx['note'].toString().isNotEmpty
                      ? tx['note'].toString()
                      : (loc?.noDescription ?? 'No Description'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(dateStr, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isPositive ? '+' : '-'} Rs. ${CurrencyFormatter.format(amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isPositive ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${loc?.balColon ?? 'Bal:'} Rs. ${CurrencyFormatter.format(runningBal)}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProductsTab() {
    if (_productBreakdown.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(
              loc?.noProductStockBatchesLinked ?? 'No product stock batches linked to this investor',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _productBreakdown.length,
      itemBuilder: (context, i) {
        final p = _productBreakdown[i];
        final batchNo = p['container_no'] ?? '-';
        final name = p['product_name'] ?? '';
        final unit = p['unit'] ?? '';
        final recQty = (p['received_qty'] as num?)?.toDouble() ?? 0.0;
        final soldQty = (p['sold_qty'] as num?)?.toDouble() ?? 0.0;
        final remQty = (p['remaining_qty'] as num?)?.toDouble() ?? 0.0;
        final investment = (p['total_investment'] as num?)?.toDouble() ?? 0.0;
        final sales = (p['sales_revenue'] as num?)?.toDouble() ?? 0.0;
        final profit = (p['realized_profit'] as num?)?.toDouble() ?? 0.0;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${loc?.batchColon ?? 'Batch:'} $batchNo',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStockPill(loc?.received ?? 'Received', '$recQty $unit', Colors.blue.shade700),
                    _buildStockPill(loc?.sold ?? 'Sold', '$soldQty $unit', Colors.orange.shade700),
                    _buildStockPill(loc?.remaining ?? 'Remaining', '$remQty $unit', Colors.teal.shade700),
                  ],
                ),
                const Divider(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildValColumn(loc?.investment ?? 'Investment', 'Rs. ${CurrencyFormatter.format(investment)}', Colors.grey.shade800),
                    _buildValColumn(loc?.salesRevenue ?? 'Sales Revenue', 'Rs. ${CurrencyFormatter.format(sales)}', Colors.grey.shade800),
                    _buildValColumn(loc?.realizedProfit ?? 'Realized Profit', 'Rs. ${CurrencyFormatter.format(profit)}', profit >= 0 ? Colors.green.shade700 : Colors.red.shade700),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStockPill(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildValColumn(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
