import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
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

enum _PayMode { cash, bank }

/* ========================= PARTY LIST SCREEN ========================= */

class PartyListScreen extends StatefulWidget {
  const PartyListScreen({super.key});

  @override
  State<PartyListScreen> createState() => _PartyListScreenState();
}

class _PartyListScreenState extends State<PartyListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool loading = true;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> suppliers = [];

  final _customerSearchCtrl = TextEditingController();
  final _supplierSearchCtrl = TextEditingController();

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
    _customerSearchCtrl.dispose();
    _supplierSearchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }


  Future<void> _load() async {
    _userRole = await UserDao.getUserRole();
    final businessId = await UserDao.getActiveBusinessId();
    customers = await PartyDao.getPartySummary(businessId: businessId, type: 'customer');
    suppliers = await PartyDao.getPartySummary(businessId: businessId, type: 'supplier');

    filteredCustomers = List.from(customers);
    filteredSuppliers = List.from(suppliers);

    if (mounted) setState(() => loading = false);
  }

  void _searchCustomers(String value) {
    setState(() {
      filteredCustomers = customers.where((p) {
        final name = (p['name'] ?? '').toString().toLowerCase();
        final idStr = (p['id'] ?? '').toString().toLowerCase();
        return name.contains(value.toLowerCase()) || 
               idStr.contains(value.toLowerCase());
      }).toList();
    });
  }

  void _searchSuppliers(String value) {
    setState(() {
      filteredSuppliers = suppliers.where((p) {
        final name = (p['name'] ?? '').toString().toLowerCase();
        final idStr = (p['id'] ?? '').toString().toLowerCase();
        return name.contains(value.toLowerCase()) || 
               idStr.contains(value.toLowerCase());
      }).toList();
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
      final recoveries = await TransactionDao.fetchDailyRecoveries(range.start, range.end);
      if (recoveries.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No recoveries found for selected period.')),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: \$e')),
      );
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
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
      icon: const Icon(Icons.picture_as_pdf, size: 20),
      label: Text(
        isMobile ? 'Recovery PDF (Range)' : 'Recovery Report (Period)',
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
                        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
                        child: _buildRecoveryReportButton(isMobile: true),
                      )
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
                        ? const Center(child: CircularProgressIndicator())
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
                          isMobile ? 'Recovery PDF' : 'Print Recovery Sheet',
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
        child: Text(isCustomer ? (loc?.noCustomers ?? 'No customers found') : (loc?.noSuppliers ?? 'No suppliers found')),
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
          final double pending = total - settled;

          final bool isZero = pending.abs() < 0.001;

          final Color statusColor = isZero
              ? Colors.grey
              : isCustomer
                  ? (pending > 0.001 ? Theme.of(context).colorScheme.error : AppColors.success)
                  : (pending > 0.001 ? Theme.of(context).colorScheme.error : AppColors.success);

          final String statusText;
          if (isZero) {
            statusText = loc?.settled ?? 'Settled';
          } else if (isCustomer) {
            statusText = pending > 0.001 ? (loc?.toReceive ?? 'To Receive') : 'To Pay (Advance)';
          } else {
            statusText = pending > 0.001 ? (loc?.toPay ?? 'To Pay') : 'To Receive (Advance)';
          }

          final String pendingDisplay = isZero
              ? 'Rs 0.00'
              : pending < 0
                  ? '- Rs ${CurrencyFormatter.format(pending.abs())}'
                  : 'Rs ${CurrencyFormatter.format(pending.abs())}';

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
                          '${loc?.total ?? 'Total'}: Rs ${CurrencyFormatter.format(total)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '${loc?.paid ?? 'Paid'}: Rs ${CurrencyFormatter.format(settled)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.primary.withValues(alpha: 0.7),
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
                        icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
                        onPressed: () => _deleteParty(p),
                      ),
                    if (!isZero && (isCustomer || _userRole != 'SALESMAN')) ...[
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
                        child: Text(isCustomer ? (loc?.receive ?? 'Receive') : (loc?.pay ?? 'Pay')),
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

    return AppCard(
      padding: EdgeInsets.zero,
      child: AppPaginatedTable<Map<String, dynamic>>(
        items: data,
        columns: [
          DataColumn(label: Text(loc?.nameUpper ?? 'NAME')),
          DataColumn(label: Text(loc?.totalUpper ?? 'TOTAL')),
          DataColumn(label: Text(loc?.paidReceivedUpper ?? 'PAID / RECEIVED')),
          DataColumn(label: Text(loc?.pendingUpper ?? 'PENDING')),
          DataColumn(label: Text(loc?.statusUpper ?? 'STATUS')),
          DataColumn(label: Text(loc?.actionUpper ?? 'ACTION')),
        ],
        buildRow: (p) {
          final double total = (p['total_amount'] as num?)?.toDouble() ?? 0;
          final double settled = (p['settled_amount'] as num?)?.toDouble() ?? 0;
          final double pending = total - settled;

          final bool isZero = pending.abs() < 0.001;

          final Color statusColor = isZero
              ? Colors.grey
              : isCustomer
                  ? (pending > 0.001 ? Theme.of(context).colorScheme.error : AppColors.success)
                  : (pending > 0.001 ? Theme.of(context).colorScheme.error : AppColors.success);

          final String statusText;
          if (isZero) {
            statusText = loc?.settled ?? 'Settled';
          } else if (isCustomer) {
            statusText = pending > 0.001 ? (loc?.toReceive ?? 'To Receive') : 'To Pay (Advance)';
          } else {
            statusText = pending > 0.001 ? (loc?.toPay ?? 'To Pay') : 'To Receive (Advance)';
          }

          final String pendingDisplay = isZero
              ? 'Rs 0.00'
              : pending < 0
                  ? '- Rs ${CurrencyFormatter.format(pending.abs())}'
                  : 'Rs ${CurrencyFormatter.format(pending.abs())}';

          return DataRow(
            cells: [
              DataCell(Text(p['name'])),
              DataCell(Text('Rs ${CurrencyFormatter.format(total)}')),
              DataCell(
                Text(
                  'Rs ${CurrencyFormatter.format(settled)}',
                  style: TextStyle(color: AppColors.primary),
                ),
              ),
              DataCell(
                Text(
                  pendingDisplay,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DataCell(
                Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'View Ledger',
                      icon: const Icon(Icons.receipt_long),
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.partyLedger,
                          arguments: p,
                        );
                      },
                    ),
                    if (!isZero && (isCustomer || _userRole != 'SALESMAN'))
                      ElevatedButton(
                        onPressed: () => _openSettlement(p, isCustomer),
                        child: Text(isCustomer ? (loc?.receive ?? 'Receive') : (loc?.pay ?? 'Pay')),
                      ),
                    if (_userRole != 'SALESMAN')
                      IconButton(
                        tooltip: 'Delete Party',
                        icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                        onPressed: () => _deleteParty(p),
                      ),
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

    final amountCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();

    _PayMode mode = _PayMode.cash;
    DateTime date = DateTime.now();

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
        builder: (context, setM) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isCustomer ? 'Receive Payment' : 'Pay Supplier',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 📊 TOTAL PAYABLE / RECEIVABLE SUMMARY CARD
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: (pending > 0
                        ? (isCustomer ? Colors.green.shade50 : Colors.orange.shade50)
                        : (pending < 0 ? Colors.blue.shade50 : Colors.grey.shade100)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (pending > 0
                          ? (isCustomer ? Colors.green.shade300 : Colors.orange.shade300)
                          : (pending < 0 ? Colors.blue.shade300 : Colors.grey.shade300)),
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
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pending.abs() < 0.001
                                  ? Colors.grey.shade200
                                  : (pending > 0
                                      ? (isCustomer ? Colors.green.shade100 : Colors.orange.shade100)
                                      : Colors.blue.shade100),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              pending.abs() < 0.001
                                  ? 'Settled (برابر)'
                                  : (isCustomer
                                      ? (pending > 0 ? 'Receivable (لینا ہے)' : 'Advance Credit (اضافی)')
                                      : (pending > 0 ? 'Payable (دینا ہے)' : 'Advance (اضافی دیا)')),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: pending.abs() < 0.001
                                    ? Colors.grey.shade800
                                    : (pending > 0
                                        ? (isCustomer ? Colors.green.shade800 : Colors.orange.shade800)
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
                                ? 'Status:'
                                : (isCustomer ? 'Total Receivable:' : 'Total Payable:'),
                            style: const TextStyle(fontSize: 12, color: Colors.black87),
                          ),
                          Text(
                            pending.abs() < 0.001
                                ? 'Rs 0.00 (Settled)'
                                : 'Rs ${CurrencyFormatter.format(pending.abs())}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: pending.abs() < 0.001
                                  ? Colors.black54
                                  : (pending > 0
                                      ? (isCustomer ? Colors.green.shade700 : Colors.orange.shade800)
                                      : Colors.blue.shade700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (uniquePendingBills.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        isExpanded: true,
                        hint: const Text('All Bills (Account Payment)'),
                        value: selectedBillNo,
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Bills (Account Payment)'),
                          ),
                          ...uniquePendingBills.map((bill) {
                            final bNo = bill['bill_no']?.toString() ?? 'N/A';
                            final bPending = (bill['pending'] as num?)?.toDouble() ?? 0.0;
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
                          final pVal = (bill['pending'] as num?)?.toDouble() ?? 0.0;
                          setM(() {
                            selectedBillNo = v;
                            selectedBillPending = pVal;
                            if (amountCtrl.text.isEmpty || amountCtrl.text == '0') {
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
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),

                const SizedBox(height: 12),

                /// PAYMENT MODE
                ToggleButtons(
                  isSelected: [mode == _PayMode.cash, mode == _PayMode.bank],
                  onPressed: (i) => setM(() => mode = _PayMode.values[i]),
                  children: [
                    Padding(padding: const EdgeInsets.all(10), child: Text(loc?.cash ?? 'Cash')),
                    Padding(padding: const EdgeInsets.all(10), child: Text(loc?.bank ?? 'Bank')),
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
                  TextField(
                    controller: bankCtrl,
                    decoration: InputDecoration(labelText: loc?.bankName ?? 'Bank Name'),
                  ),
                  TextField(
                    controller: accCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.accountNo ?? 'Account No',
                    ),
                  ),
                  TextField(
                    controller: refCtrl,
                    decoration: InputDecoration(labelText: loc?.reference ?? 'Reference'),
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
                        _msg(loc?.amountMustBeGreaterThanZero ?? 'Amount must be greater than zero');
                        return;
                      }

                      /// BILL PAYMENT VALIDATION
                      if (selectedBillNo != null) {
                        if (amt > selectedBillPending + 0.01) {
                          _msg(
                            '${loc?.amountCannotExceedBillPending ?? 'Amount cannot exceed bill pending'} '
                            '(Rs ${CurrencyFormatter.format(selectedBillPending)})',
                          );
                          return;
                        }
                      }

                      /// BANK VALIDATION
                      if (mode == _PayMode.bank && bankCtrl.text.trim().isEmpty) {
                        _msg(loc?.bankNameRequired ?? 'Bank name is required');
                        return;
                      }

                      setM(() => isSaving = true);

                      try {
                        await PartyDao.settleAmount(
                          partyId: partyId,
                          amount: amt,
                          isCustomer: isCustomer,
                          paymentType: mode == _PayMode.cash ? 'cash' : 'bank',
                          paymentDate: date,
                          bankName: bankCtrl.text.trim(),
                          account: accCtrl.text.trim(),
                          ref: refCtrl.text.trim(),
                          billNo: selectedBillNo,
                        );

                        if (!context.mounted) return;

                        Navigator.pop(context);
                        _load();
                      } catch (e) {
                        setM(() => isSaving = false);
                        _msg('Error saving payment: $e');
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(loc?.save ?? 'Save'),
            ),
          ],
        ),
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
        title: const Text('Delete Party'),
        content: Text('Are you sure you want to delete ${p['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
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
          content: const Text('Cannot delete party. It has transaction history.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } else {
      _load();
    }
  }
}
