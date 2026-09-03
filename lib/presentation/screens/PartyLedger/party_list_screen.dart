import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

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

  @override
  void dispose() {
    _tabController.dispose();
    _customerSearchCtrl.dispose();
    _supplierSearchCtrl.dispose();
    super.dispose();
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return LayoutBuilder(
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
              ? 'Rs 0'
              : pending < 0
                  ? '- Rs ${pending.abs().toStringAsFixed(0)}'
                  : 'Rs ${pending.abs().toStringAsFixed(0)}';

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
                          '${loc?.total ?? 'Total'}: Rs ${total.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '${loc?.paid ?? 'Paid'}: Rs ${settled.toStringAsFixed(0)}',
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
                    if (pending > 0 && (isCustomer || _userRole != 'SALESMAN')) ...[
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
              ? 'Rs 0'
              : pending < 0
                  ? '- Rs ${pending.abs().toStringAsFixed(0)}'
                  : 'Rs ${pending.abs().toStringAsFixed(0)}';

          return DataRow(
            cells: [
              DataCell(Text(p['name'])),
              DataCell(Text('Rs ${total.toStringAsFixed(0)}')),
              DataCell(
                Text(
                  'Rs ${settled.toStringAsFixed(0)}',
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
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              DataCell(
                Row(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.partyLedger,
                          arguments: p,
                        );
                      },
                      child: Text(loc?.ledger ?? 'Ledger'),
                    ),
                    if (_userRole != 'SALESMAN')
                      IconButton(
                        icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
                        onPressed: () => _deleteParty(p),
                      ),
                    if (pending > 0 && (isCustomer || _userRole != 'SALESMAN'))
                      ElevatedButton(
                        onPressed: () => _openSettlement(p, isCustomer),
                        child: Text(isCustomer ? (loc?.receive ?? 'Receive') : (loc?.pay ?? 'Pay')),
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

  Future<void> _openSettlement(
    Map<String, dynamic> party,
    bool isCustomer,
  ) async {
    final amountCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();

    String? selectedBillNo;
    double selectedBillPending = 0;

    DateTime date = DateTime.now();
    _PayMode mode = _PayMode.cash;

    final double total = (party['total_amount'] as num?)?.toDouble() ?? 0;

    final double settled = (party['settled_amount'] as num?)?.toDouble() ?? 0;

    final double pending = total - settled;

    final pendingBills = await PartyDao.getPendingBills(party['id']);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => FocusScope(
        canRequestFocus: true,
        child: StatefulBuilder(
          builder: (context, setM) {
            final loc = AppLocalizations.of(context);
            return AlertDialog(
            title: Text(isCustomer ? (loc?.receiveAmount ?? 'Receive Amount') : (loc?.payAmount ?? 'Pay Amount')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${loc?.pending ?? 'Pending'}: Rs ${pending.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 10),

                  /// BILL SELECTION (OPTIONAL)
                  SizedBox(
                    width: 350,
                    child: AppDropdown<String>(
                      value: selectedBillNo,
                      label: loc?.againstBillOptional ?? 'Against Bill (Optional)',
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(loc?.lumpSumNoBill ?? 'Lump Sum (No Bill)'),
                        ),

                        ...pendingBills.map((b) {
                          final billPending = (b['pending'] as num).toDouble();

                          return DropdownMenuItem<String>(
                            value: b['bill_no'] as String,
                            child: Text(
                              '${loc?.billNumber ?? 'Bill #'} ${b['bill_no']} '
                              '(${loc?.pending ?? 'Pending'} Rs ${billPending.toStringAsFixed(2)})',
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

                        final bill = pendingBills.firstWhere(
                          (b) => b['bill_no'] == v,
                        );

                        setM(() {
                          selectedBillNo = v;
                          selectedBillPending = (bill['pending'] as num)
                              .toDouble();
                        });
                      },
                    ),
                  ),

                  const SizedBox(height: 6),

                  if (selectedBillNo != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${loc?.billPending ?? 'Bill Pending'}: Rs ${selectedBillPending.toStringAsFixed(0)}',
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
                    keyboardType: TextInputType.number,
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
                onPressed: () => Navigator.pop(context),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),

              ElevatedButton(
                onPressed: () async {
                  final amt = double.tryParse(amountCtrl.text) ?? 0;

                  if (amt <= 0) {
                    _msg(loc?.amountMustBeGreaterThanZero ?? 'Amount must be greater than zero');
                    return;
                  }

                  /// BILL PAYMENT VALIDATION
                  if (selectedBillNo != null) {
                    if (amt > selectedBillPending) {
                      _msg(
                        '${loc?.amountCannotExceedBillPending ?? 'Amount cannot exceed bill pending'} '
                        '(Rs ${selectedBillPending.toStringAsFixed(0)})',
                      );
                      return;
                    }
                  }
                  /// LUMP SUM VALIDATION
                  else {
                    if (amt > pending) {
                      _msg(
                        '${loc?.amountCannotExceedTotalPending ?? 'Amount cannot exceed total pending'} '
                        '(Rs ${pending.toStringAsFixed(0)})',
                      );
                      return;
                    }
                  }

                  /// BANK VALIDATION
                  if (mode == _PayMode.bank && bankCtrl.text.trim().isEmpty) {
                    _msg(loc?.bankNameRequired ?? 'Bank name is required');
                    return;
                  }

                  await PartyDao.settleAmount(
                    partyId: party['id'],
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
                },
                child: Text(loc?.save ?? 'Save'),
              ),
            ],
          );
          },
        ),
      ),
    );
  }

  void _msg(String text) {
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
