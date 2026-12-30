import 'dart:async';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/shimmer_loading.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

enum _PayMode { cash, bank, advance }

/* ========================= PARTY LIST SCREEN ========================= */

class PartyListScreen extends StatefulWidget {
  const PartyListScreen({super.key});

  @override
  State<PartyListScreen> createState() => _PartyListScreenState();
}

class _PartyListScreenState extends State<PartyListScreen>
    with SingleTickerProviderStateMixin {
  AppLocalizations? get loc => AppLocalizations.of(context);
  late final TabController _tabController;

  bool loading = true;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> suppliers = [];

  final _customerSearchCtrl = TextEditingController();
  final _supplierSearchCtrl = TextEditingController();
  Timer? _customerSearchDebounce;
  Timer? _supplierSearchDebounce;

  List<Map<String, dynamic>> filteredCustomers = [];
  List<Map<String, dynamic>> filteredSuppliers = [];

  String _userRole = 'SUPER_ADMIN';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
    CloudSyncService().syncFinishedTrigger.addListener(_load);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_load);
    _customerSearchDebounce?.cancel();
    _supplierSearchDebounce?.cancel();
    _customerSearchCtrl.dispose();
    _supplierSearchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _filterPartyList(
    List<Map<String, dynamic>> source,
    String rawQuery,
  ) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return List.from(source);

    final matched = <Map<String, dynamic>>[];
    for (final p in source) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      final phone = (p['phone'] ?? '').toString().toLowerCase();
      final idStr = (p['id'] ?? '').toString().toLowerCase();
      final father = (p['father_name'] ?? '').toString().toLowerCase();
      final cnic = (p['cnic'] ?? '').toString().toLowerCase();
      final address = (p['address'] ?? '').toString().toLowerCase();

      if (name.contains(q) ||
          phone.contains(q) ||
          idStr.contains(q) ||
          father.contains(q) ||
          cnic.contains(q) ||
          address.contains(q)) {
        matched.add(p);
      }
    }

    int rankOf(Map<String, dynamic> p) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      final phone = (p['phone'] ?? '').toString().toLowerCase();
      final idStr = (p['id'] ?? '').toString().toLowerCase();
      if (idStr == q || name == q || phone == q) return 0;
      if (name.startsWith(q) || phone.startsWith(q)) return 1;
      return 2;
    }

    matched.sort((a, b) {
      final r = rankOf(a).compareTo(rankOf(b));
      if (r != 0) return r;
      return (a['name'] ?? '')
          .toString()
          .toLowerCase()
          .compareTo((b['name'] ?? '').toString().toLowerCase());
    });
    return matched;
  }

  Future<void> _load() async {
    final results = await Future.wait([
      UserDao.getUserRole(),
      UserDao.getActiveBusinessId(),
    ]);
    _userRole = results[0] as String;
    final businessId = results[1] as int;

    final partyLists = await Future.wait([
      PartyDao.getPartySummary(businessId: businessId, type: 'customer'),
      PartyDao.getPartySummary(businessId: businessId, type: 'supplier'),
    ]);
    customers = partyLists[0];
    suppliers = partyLists[1];

    filteredCustomers = _filterPartyList(customers, _customerSearchCtrl.text);
    filteredSuppliers = _filterPartyList(suppliers, _supplierSearchCtrl.text);

    if (mounted) setState(() => loading = false);

    // Run remote balance rescue asynchronously without blocking initial screen load or search UI
    unawaited(
      CloudSyncService().rescueImportedPartyBalances().then((restored) async {
        if (restored > 0 && mounted) {
          final refreshed = await Future.wait([
            PartyDao.getPartySummary(businessId: businessId, type: 'customer'),
            PartyDao.getPartySummary(businessId: businessId, type: 'supplier'),
          ]);
          if (!mounted) return;
          setState(() {
            customers = refreshed[0];
            suppliers = refreshed[1];
            filteredCustomers =
                _filterPartyList(customers, _customerSearchCtrl.text);
            filteredSuppliers =
                _filterPartyList(suppliers, _supplierSearchCtrl.text);
          });
        }
      }),
    );
  }

  void _searchCustomers(String value) {
    _customerSearchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => filteredCustomers = List.from(customers));
      return;
    }
    _customerSearchDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        filteredCustomers = _filterPartyList(customers, value);
      });
    });
  }

  void _searchSuppliers(String value) {
    _supplierSearchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => filteredSuppliers = List.from(suppliers));
      return;
    }
    _supplierSearchDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        filteredSuppliers = _filterPartyList(suppliers, value);
      });
    });
  }

  Future<void> _showRecoveryDatePicker() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      _generateDailyRecoveryReport(picked);
    }
  }

  Future<void> _generateDailyRecoveryReport(DateTimeRange range) async {
    setState(() => loading = true);
    try {
      final recoveries = await TransactionDao.fetchDailyRecoveries(
        range.start,
        range.end,
      );
      if (recoveries.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              loc?.noRecoveriesFound ??
                  'No recoveries found for selected period.',
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      // Stop the loading spinner before launching the PDF print dialog,
      // as Printing.layoutPdf will block until the dialog is closed.
      setState(() => loading = false);

      await PdfService.generateDailyRecoveryReportPdf(
        context: context,
        dateRange: range,
        recoveries: recoveries,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${loc?.error ?? "Error"}: $e')));
    } finally {
      if (mounted && loading) {
        setState(() => loading = false);
      }
    }
  }

  Widget _buildRecoveryReportButton({bool isMobile = false}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green, // A distinct cool color
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      icon: const Icon(Icons.picture_as_pdf, size: 20),
      label: Text(
        isMobile
            ? (loc?.recoveryPdfRange ?? 'Recovery PDF (Range)')
            : (loc?.recoveryReportPeriod ?? 'Recovery Report (Period)'),
      ),
      onPressed: _showRecoveryDatePicker,
    );
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bool showSidebar = width >= kTabletWidth;

          return Scaffold(
            appBar: showSidebar
                ? null
                : AppBar(
                    title: Text(
                      loc?.partiesTitle ?? 'Parties (Khata)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    centerTitle: true,
                    elevation: 0,
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    actions: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8.0,
                          horizontal: 8.0,
                        ),
                        child: _buildRecoveryReportButton(isMobile: true),
                      ),
                    ],
                  ),
            drawer: showSidebar
                ? null
                : const Sidebar(activeRoute: AppRoutes.parties),
            body: Row(
              children: [
                if (showSidebar) const Sidebar(activeRoute: AppRoutes.parties),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(width < 600 ? 16 : 24),
                    child: loading
                        ? const ListShimmerSkeleton(
                            itemCount: 7,
                            itemHeight: 68,
                          )
                        : _content(isMobile: width < 600),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _content({required bool isMobile}) {
    final textTheme = Theme.of(context).textTheme;
    final loc = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isMobile) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc?.khataAccounts ?? 'Khata (Accounts)',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              _buildRecoveryReportButton(isMobile: false),
            ],
          ),
          const SizedBox(height: 16),
        ],
        TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primary,
          tabs: [
            Tab(text: loc?.customers ?? 'Customers'),
            Tab(text: loc?.suppliers ?? 'Suppliers'),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _customerSearchCtrl,
                          label: loc?.searchCustomer ?? 'Search Customer',
                          onChanged: _searchCustomers,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _customerSearchCtrl.clear();
                              _searchCustomers('');
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        icon: const Icon(Icons.print, size: 20),
                        label: Text(
                          isMobile
                              ? (loc?.recoveryPdf ?? 'Recovery PDF')
                              : (loc?.printRecoverySheet ??
                                    'Print Recovery Sheet'),
                        ),
                        onPressed: () async {
                          await PdfService.generateCustomerRecoverySheet(
                            context: context,
                            customers: customers,
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: _tableOrList(
                        filteredCustomers,
                        isCustomer: true,
                        isMobile: isMobile,
                      ),
                    ),
                  ),
                ],
              ),

              Column(
                children: [
                  AppTextField(
                    controller: _supplierSearchCtrl,
                    label: loc?.searchSupplier ?? 'Search Supplier',
                    onChanged: _searchSuppliers,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _supplierSearchCtrl.clear();
                        _searchSuppliers('');
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: _tableOrList(
                        filteredSuppliers,
                        isCustomer: false,
                        isMobile: isMobile,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /* ========================= TABLE ========================= */

  /* ========================= TABLE OR LIST ========================= */

  Widget _tableOrList(
    List<Map<String, dynamic>> data, {
    required bool isCustomer,
    required bool isMobile,
  }) {
    final loc = AppLocalizations.of(context);
    if (data.isEmpty) {
      return Center(
        child: Text(
          isCustomer
              ? (loc?.noCustomers ?? 'No customers found')
              : (loc?.noSuppliers ?? 'No suppliers found'),
        ),
      );
    }

    if (isMobile) {
      return ListView.separated(
        itemCount: data.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = data[index];
          final double total = (p['total_amount'] as num?)?.toDouble() ?? 0;
          final double settled = (p['settled_amount'] as num?)?.toDouble() ?? 0;
          double pending = total - settled;
          if (total == 0 && settled == 0) {
            final b = (p['balance'] as num?)?.toDouble() ?? 0;
            pending = isCustomer ? b : -b;
          }

          final bool isZero = pending.abs() < 0.001;

          final Color statusColor = isZero
              ? Colors.grey
              : isCustomer
              ? (pending > 0.001
                    ? AppColors.success
                    : Theme.of(context).colorScheme.error)
              : (pending > 0.001
                    ? Theme.of(context).colorScheme.error
                    : AppColors.success);

          final String statusText;
          if (isZero) {
            statusText = loc?.settled ?? 'Settled';
          } else if (isCustomer) {
            statusText = pending > 0.001
                ? (loc?.toReceive ?? 'To Receive')
                : (loc?.toPayAdvance ?? 'To Pay (Advance)');
          } else {
            statusText = pending > 0.001
                ? (loc?.toPay ?? 'To Pay')
                : (loc?.toReceiveAdvance ?? 'To Receive (Advance)');
          }

          final String pendingDisplay = isZero
              ? 'Rs 0.00'
              : pending < 0
              ? '- Rs ${CurrencyFormatter.format(pending.abs())}'
              : 'Rs ${CurrencyFormatter.format(pending.abs())}';

          final bool isSettledZero = settled.abs() < 0.001;
          final bool isPaymentReceived =
              isCustomer ? settled > 0.001 : settled < -0.001;
          final Color settledColor = isSettledZero
              ? Colors.grey
              : (isPaymentReceived
                  ? AppColors.success
                  : Theme.of(context).colorScheme.error);
          final String settledLabel = isSettledZero
              ? (isCustomer
                  ? (loc?.received ?? 'Received')
                  : (loc?.paid ?? 'Paid'))
              : (isPaymentReceived
                  ? (loc?.received ?? 'Received')
                  : (loc?.paid ?? 'Paid'));

          return AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        p['name'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${loc?.total ?? 'Total'}: Rs ${CurrencyFormatter.format(total)}${(p['return_amount'] as num?)?.toDouble() != null && (p['return_amount'] as num).toDouble() > 0.001 ? ' (Ret: Rs ${CurrencyFormatter.format((p['return_amount'] as num).toDouble())})' : ''}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '$settledLabel: Rs ${CurrencyFormatter.format(settled)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: settledColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${loc?.pending ?? 'Pending'}: $pendingDisplay',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.history, size: 18),
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.partyLedger,
                          arguments: p,
                        );
                      },
                      label: Text(loc?.ledger ?? 'Ledger'),
                    ),
                    if (_userRole != 'SALESMAN')
                      IconButton(
                        icon: Icon(
                          Icons.delete,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: () => _deleteParty(p),
                      ),
                    if (isCustomer || _userRole != 'SALESMAN') ...[
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _openSettlement(p, isCustomer),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                        ),
                        child: Text(loc?.payOrReceive ?? 'Pay / Receive'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AppPaginatedTable<Map<String, dynamic>>(
        items: data,
        columns: [
          const DataColumn(
            label: Text(
              '#',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.nameUpper ?? 'NAME',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.totalUpper ?? 'TOTAL',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.paidReceivedUpper ?? 'PAID / RECEIVED',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.pendingUpper ?? 'PENDING',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.statusUpper ?? 'STATUS',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.actionUpper ?? 'ACTION',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ],
        buildIndexedRow: (index, p) {
          final double total = (p['total_amount'] as num?)?.toDouble() ?? 0;
          final double settled = (p['settled_amount'] as num?)?.toDouble() ?? 0;
          double pending = total - settled;
          if (total == 0 && settled == 0) {
            final b = (p['balance'] as num?)?.toDouble() ?? 0;
            pending = isCustomer ? b : -b;
          }

          final bool isZero = pending.abs() < 0.001;

          final Color statusColor = isZero
              ? Colors.grey
              : isCustomer
              ? (pending > 0.001
                    ? const Color(0xFF059669)
                    : const Color(0xFFDC2626))
              : (pending > 0.001
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF059669));

          final String statusText;
          if (isZero) {
            statusText = loc?.settled ?? 'Settled';
          } else if (isCustomer) {
            statusText = pending > 0.001
                ? (loc?.toReceive ?? 'To Receive')
                : (loc?.toPayAdvance ?? 'To Pay (Advance)');
          } else {
            statusText = pending > 0.001
                ? (loc?.toPay ?? 'To Pay')
                : (loc?.toReceiveAdvance ?? 'To Receive (Advance)');
          }

          final String pendingDisplay = isZero
              ? 'Rs 0.00'
              : pending < 0
              ? '- Rs ${CurrencyFormatter.format(pending.abs())}'
              : 'Rs ${CurrencyFormatter.format(pending.abs())}';

          final bool isSettledZero = settled.abs() < 0.001;
          final bool isPaymentReceived =
              isCustomer ? settled > 0.001 : settled < -0.001;
          final Color settledColor = isSettledZero
              ? const Color(0xFF475569)
              : (isPaymentReceived
                  ? const Color(0xFF059669)
                  : const Color(0xFFDC2626));

          return DataRow(
            cells: [
              // SR NO
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ),

              // Name
              DataCell(
                Text(
                  p['name'] ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),

              // Total
              DataCell(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rs ${CurrencyFormatter.format(total)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF334155),
                      ),
                    ),
                    if ((p['return_amount'] as num?)?.toDouble() != null &&
                        (p['return_amount'] as num).toDouble() > 0.001)
                      Text(
                        'Ret: Rs ${CurrencyFormatter.format((p['return_amount'] as num).toDouble())}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.deepOrange,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),

              // Paid / Received
              DataCell(
                Text(
                  'Rs ${CurrencyFormatter.format(settled)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: settledColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              // Pending
              DataCell(
                Text(
                  pendingDisplay,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),

              // Status
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),

              // Actions
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: loc?.viewLedger ?? 'View Ledger',
                      child: IconButton(
                        icon: const Icon(
                          Icons.receipt_long,
                          color: Color(0xFF475569),
                        ),
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.partyLedger,
                            arguments: p,
                          );
                        },
                      ),
                    ),
                    if (isCustomer || _userRole != 'SALESMAN') ...[
                      const SizedBox(width: 4),
                      ElevatedButton(
                        onPressed: () => _openSettlement(p, isCustomer),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                        ),
                        child: Text(loc?.payOrReceive ?? 'Pay / Receive'),
                      ),
                    ],
                    if (_userRole != 'SALESMAN') ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: loc?.deleteParty ?? 'Delete Party',
                        child: IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          onPressed: () => _deleteParty(p),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /* ========================= PAY / RECEIVE ========================= */

  void _openSettlement(Map<String, dynamic> party, bool isCustomer) async {
    final loc = AppLocalizations.of(context);
    final partyId = (party['id'] as num).toInt();
    final summary = await PartyDao.partySummaryByItems(partyId);
    final double pending = (summary['balance'] as num?)?.toDouble() ?? 0.0;
    final double availableAdv =
        (summary['extra_amount'] as num?)?.toDouble() ?? 0.0;
    final businessId = await UserDao.getActiveBusinessId();
    final bankAccounts = await BankAccountDao.getAllAccounts(businessId);

    final amountCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    int? selectedBankAccountId;
    if (bankAccounts.isNotEmpty) {
      selectedBankAccountId = bankAccounts.first['id'] as int;
      bankCtrl.text = bankAccounts.first['bank_name']?.toString() ?? '';
      accCtrl.text = bankAccounts.first['account_number']?.toString() ?? '';
    }

    _PayMode mode = _PayMode.cash;
    DateTime date = DateTime.now();
    bool isCashIn = isCustomer ? (pending >= -0.001) : (pending < -0.001);

    List<Map<String, dynamic>> pendingBills = [];
    String? selectedBillNo;
    double selectedBillPending = 0;
    bool isSaving = false;

    pendingBills = await PartyDao.getPendingBills(partyId);

    // Deduplicate pending bills by bill_no to prevent Dropdown duplicate value crashes
    final seenBills = <String>{};
    final uniquePendingBills = <Map<String, dynamic>>[];
    for (final bill in pendingBills) {
      final bNo = bill['bill_no']?.toString();
      if (bNo != null && bNo.isNotEmpty && !seenBills.contains(bNo)) {
        seenBills.add(bNo);
        uniquePendingBills.add(bill);
      }
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (context, setM) {
          final bool isNormalDirection =
              (isCustomer && isCashIn) || (!isCustomer && !isCashIn);
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              loc?.payOrReceive ?? 'Pay / Receive',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 🔁 TWO BUTTONS: PAY vs RECEIVE
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => setM(() {
                            isCashIn = false;
                            if (!((isCustomer && isCashIn) ||
                                (!isCustomer && !isCashIn))) {
                              selectedBillNo = null;
                              selectedBillPending = 0;
                              if (mode == _PayMode.advance)
                                mode = _PayMode.cash;
                            }
                          }),
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                          ),
                          label: Text(
                            loc?.pay ?? 'Pay',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: !isCashIn
                                ? Colors.orange.shade700
                                : Colors.grey.shade200,
                            foregroundColor: !isCashIn
                                ? Colors.white
                                : Colors.black87,
                            elevation: !isCashIn ? 2 : 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => setM(() {
                            isCashIn = true;
                            if (!((isCustomer && isCashIn) ||
                                (!isCustomer && !isCashIn))) {
                              selectedBillNo = null;
                              selectedBillPending = 0;
                              if (mode == _PayMode.advance)
                                mode = _PayMode.cash;
                            }
                          }),
                          icon: const Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                          ),
                          label: Text(
                            loc?.receive ?? 'Receive',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isCashIn
                                ? Colors.green.shade700
                                : Colors.grey.shade200,
                            foregroundColor: isCashIn
                                ? Colors.white
                                : Colors.black87,
                            elevation: isCashIn ? 2 : 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCashIn
                        ? (isCustomer
                              ? (loc?.receivingFromCustomer ??
                                    'Receiving money from customer')
                              : (loc?.receivingFromSupplier ??
                                    'Receiving money from supplier'))
                        : (isCustomer
                              ? (loc?.payingToCustomer ??
                                    'Giving money to customer')
                              : (loc?.payingToSupplier ??
                                    'Giving money to supplier')),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isCashIn
                          ? Colors.green.shade800
                          : Colors.orange.shade900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 📊 TOTAL PAYABLE / RECEIVABLE SUMMARY CARD
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: (pending > 0
                          ? (isCustomer
                                ? Colors.green.shade50
                                : Colors.orange.shade50)
                          : (pending < 0
                                ? Colors.blue.shade50
                                : Colors.grey.shade100)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (pending > 0
                            ? (isCustomer
                                  ? Colors.green.shade300
                                  : Colors.orange.shade300)
                            : (pending < 0
                                  ? Colors.blue.shade300
                                  : Colors.grey.shade300)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                party['name'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: pending.abs() < 0.001
                                    ? Colors.grey.shade200
                                    : (pending > 0
                                          ? (isCustomer
                                                ? Colors.green.shade100
                                                : Colors.orange.shade100)
                                          : Colors.blue.shade100),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                pending.abs() < 0.001
                                    ? (loc?.settled ?? 'Settled')
                                    : (isCustomer
                                          ? (pending > 0
                                                ? (loc?.receivable ??
                                                      'Receivable')
                                                : (loc?.advanceCredit ??
                                                      'Advance Credit'))
                                          : (pending > 0
                                                ? (loc?.payable ?? 'Payable')
                                                : (loc?.advanceDebit ??
                                                      'Advance'))),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: pending.abs() < 0.001
                                      ? Colors.grey.shade800
                                      : (pending > 0
                                            ? (isCustomer
                                                  ? Colors.green.shade800
                                                  : Colors.orange.shade800)
                                            : Colors.blue.shade800),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              pending.abs() < 0.001
                                  ? '${loc?.status ?? "Status"}:'
                                  : (isCustomer
                                        ? (loc?.totalReceivable ??
                                              'Total Receivable:')
                                        : (loc?.totalPayable ??
                                              'Total Payable:')),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              pending.abs() < 0.001
                                  ? 'Rs 0.00 (${loc?.settled ?? "Settled"})'
                                  : 'Rs ${CurrencyFormatter.format(pending.abs())}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: pending.abs() < 0.001
                                    ? Colors.black54
                                    : (pending > 0
                                          ? (isCustomer
                                                ? Colors.green.shade700
                                                : Colors.orange.shade800)
                                          : Colors.blue.shade700),
                              ),
                            ),
                          ],
                        ),
                        if (availableAdv > 0.01) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFA7F3D0),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${loc?.advanceCredit ?? "Available Advance / Extra"}:',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                                Text(
                                  'Rs ${CurrencyFormatter.format(availableAdv)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (isNormalDirection && uniquePendingBills.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          isExpanded: true,
                          hint: Text(
                            loc?.allBillsAccountPayment ??
                                'All Bills (Account Payment)',
                          ),
                          value: selectedBillNo,
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                loc?.allBillsAccountPayment ??
                                    'All Bills (Account Payment)',
                              ),
                            ),
                            ...uniquePendingBills.map((bill) {
                              final bNo = bill['bill_no']?.toString() ?? 'N/A';
                              final bPending =
                                  (bill['pending'] as num?)?.toDouble() ?? 0.0;
                              return DropdownMenuItem<String?>(
                                value: bNo,
                                child: Text(
                                  'Bill #$bNo (Pending: Rs ${CurrencyFormatter.format(bPending)})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                          ],
                          onChanged: (v) {
                            if (v == null) {
                              setM(() {
                                selectedBillNo = null;
                                selectedBillPending = 0;
                              });
                              return;
                            }
                            final bill = uniquePendingBills.firstWhere(
                              (b) => b['bill_no'] == v,
                              orElse: () => <String, dynamic>{},
                            );
                            final pVal =
                                (bill['pending'] as num?)?.toDouble() ?? 0.0;
                            setM(() {
                              selectedBillNo = v;
                              selectedBillPending = pVal;
                              if (amountCtrl.text.isEmpty ||
                                  amountCtrl.text == '0') {
                                amountCtrl.text = pVal.toStringAsFixed(2);
                              }
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],

                  if (selectedBillNo != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${loc?.billPending ?? 'Bill Pending'}: Rs ${CurrencyFormatter.format(selectedBillPending)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue,
                        ),
                      ),
                    ),

                  const SizedBox(height: 10),

                  AppTextField(
                    controller: amountCtrl,
                    label: loc?.amount ?? 'Amount',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setM(() {}),
                  ),

                  if (selectedBillNo != null &&
                      (double.tryParse(amountCtrl.text.trim()) ?? 0.0) >
                          selectedBillPending + 0.01)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Colors.green,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${loc?.overAmount ?? "Over amount"}: Rs ${CurrencyFormatter.format((double.tryParse(amountCtrl.text.trim()) ?? 0.0) - selectedBillPending)} ${loc?.overAmountAdjustNoticeRest ?? "will adjust against other pending bills or save as advance."}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.green,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 10),

                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText:
                          loc?.noteOptional ?? 'Note / Description (Optional)',
                      hintText:
                          loc?.paymentNoteHint ??
                          'e.g. Received from shop, Online transfer ref, etc.',
                      prefixIcon: const Icon(Icons.note_alt_outlined, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  /// PAYMENT MODE
                  ToggleButtons(
                    isSelected: (isNormalDirection && availableAdv > 0.01)
                        ? [
                            mode == _PayMode.cash,
                            mode == _PayMode.bank,
                            mode == _PayMode.advance,
                          ]
                        : [mode == _PayMode.cash, mode == _PayMode.bank],
                    onPressed: (i) => setM(() {
                      if (isNormalDirection && availableAdv > 0.01) {
                        mode = _PayMode.values[i];
                        if (mode == _PayMode.advance) {
                          final maxNeeded = selectedBillPending > 0
                              ? selectedBillPending
                              : (pending > 0 ? pending : availableAdv);
                          final toFill = availableAdv >= maxNeeded
                              ? maxNeeded
                              : availableAdv;
                          amountCtrl.text = toFill.toStringAsFixed(2);
                        }
                      } else {
                        mode = i == 0 ? _PayMode.cash : _PayMode.bank;
                      }
                    }),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(loc?.cash ?? 'Cash'),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(loc?.bank ?? 'Bank'),
                      ),
                      if (isNormalDirection && availableAdv > 0.01)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(loc?.advanceCredit ?? 'Advance / Extra'),
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  /// DATE
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );

                      if (d != null) {
                        setM(() => date = d);
                      }
                    },
                    child: Text(
                      '${loc?.date ?? 'Date'}: ${date.toIso8601String().split('T').first}',
                    ),
                  ),

                  /// BANK DETAILS
                  if (mode == _PayMode.bank) ...[
                    if (bankAccounts.isNotEmpty) ...[
                      DropdownButtonFormField<int?>(
                        value: selectedBankAccountId,
                        decoration: InputDecoration(
                          labelText:
                              loc?.selectBankAccount ?? 'Select Bank Account',
                          prefixIcon: const Icon(
                            Icons.account_balance,
                            size: 20,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          ...bankAccounts.map((b) {
                            final bName = b['bank_name'] ?? 'Bank';
                            final title = b['account_title'] ?? '';
                            final accNo = b['account_number'] ?? '';
                            final bal =
                                (b['balance'] as num?)?.toDouble() ?? 0.0;
                            return DropdownMenuItem<int?>(
                              value: b['id'] as int,
                              child: Text(
                                '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }),
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text(
                              loc?.customManualBankEntry ??
                                  'Custom / Manual Bank Entry',
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setM(() {
                            selectedBankAccountId = val;
                            if (val != null) {
                              final b = bankAccounts.firstWhere(
                                (e) => e['id'] == val,
                              );
                              bankCtrl.text = b['bank_name']?.toString() ?? '';
                              accCtrl.text =
                                  b['account_number']?.toString() ?? '';
                            } else {
                              bankCtrl.clear();
                              accCtrl.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (bankAccounts.isEmpty ||
                        selectedBankAccountId == null) ...[
                      TextField(
                        controller: bankCtrl,
                        decoration: InputDecoration(
                          labelText: loc?.bankName ?? 'Bank Name',
                          hintText:
                              loc?.bankNameHint ?? 'e.g. Meezan Bank, HBL',
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: accCtrl,
                        decoration: InputDecoration(
                          labelText: loc?.accountNo ?? 'Account No',
                          hintText: loc?.accountNoHint ?? 'e.g. 010203040506',
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    TextField(
                      controller: refCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.reference ?? 'Reference / Cheque No',
                        hintText:
                            loc?.referenceNoHint ??
                            'e.g. Cheque # or Online Ref',
                      ),
                    ),
                  ],
                ],
              ),
            ),

            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(context),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),

              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        final amt = double.tryParse(amountCtrl.text) ?? 0;

                        if (amt <= 0) {
                          _msg(
                            loc?.amountMustBeGreaterThanZero ??
                                'Amount must be greater than zero',
                          );
                          return;
                        }

                        if (mode == _PayMode.advance &&
                            amt > availableAdv + 0.01) {
                          _msg(
                            'Amount cannot exceed available advance (Rs ${CurrencyFormatter.format(availableAdv)})',
                          );
                          return;
                        }

                        /// BANK VALIDATION
                        if (mode == _PayMode.bank &&
                            bankCtrl.text.trim().isEmpty) {
                          _msg(
                            loc?.bankNameRequired ?? 'Bank name is required',
                          );
                          return;
                        }

                        setM(() => isSaving = true);

                        try {
                          await PartyDao.settleAmount(
                            partyId: partyId,
                            amount: amt,
                            isCustomer: isCustomer,
                            paymentType: mode == _PayMode.advance
                                ? 'advance'
                                : (mode == _PayMode.cash ? 'cash' : 'bank'),
                            paymentDate: date,
                            bankName: bankCtrl.text.trim(),
                            account: accCtrl.text.trim(),
                            ref: refCtrl.text.trim(),
                            billNo: selectedBillNo,
                            bankAccountId: mode == _PayMode.bank
                                ? selectedBankAccountId
                                : null,
                            note: noteCtrl.text.trim().isNotEmpty
                                ? noteCtrl.text.trim()
                                : null,
                            isCashIn: isCashIn,
                          );

                          if (!context.mounted) return;

                          Navigator.pop(context);
                          _load();
                        } catch (e) {
                          setM(() => isSaving = false);
                          _msg(
                            '${loc?.errorSavingPayment ?? "Error saving payment"}: $e',
                          );
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(loc?.save ?? 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _deleteParty(Map<String, dynamic> p) async {
    final loc = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc?.deleteParty ?? 'Delete Party'),
        content: Text(
          '${loc?.deletePartyConfirm ?? "Are you sure you want to delete"} ${p['name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              loc?.delete ?? 'Delete',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final success = await PartyDao.deleteParty(p['id'] as int);
    if (!success) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc?.cannotDeletePartyHasHistory ??
                'Cannot delete party. It has transaction history.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } else {
      _load();
    }
  }
}
