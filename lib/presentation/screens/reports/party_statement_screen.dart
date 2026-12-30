import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/core/utils/whatsapp_helper.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

class PartyStatementScreen extends StatefulWidget {
  const PartyStatementScreen({super.key});

  @override
  State<PartyStatementScreen> createState() => _PartyStatementScreenState();
}

class _PartyStatementScreenState extends State<PartyStatementScreen>
    with SingleTickerProviderStateMixin {
  final PartyDao _partyDao = PartyDao();

  late TabController _tabController;

  List<Map<String, dynamic>> _allParties = [];
  List<Map<String, dynamic>> _filteredParties = [];
  String _searchQuery = '';
  String? _partyTypeFilter;

  Map<String, dynamic>? _selectedParty;
  Map<String, dynamic>? _statementData;
  List<Map<String, dynamic>> _ledgerRows = [];
  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _payments = [];

  DateTime? _startDate;
  DateTime? _endDate;

  double totalDebit = 0;
  double totalCredit = 0;
  double openingBalance = 0;
  double closingBalance = 0;
  double primaryBillsTotal = 0;
  double paymentsTotal = 0;
  double returnsTotal = 0;
  bool _loading = false;

  bool get _isCustomer =>
      (_selectedParty?['type']?.toString().toLowerCase() ?? 'customer') ==
      'customer';

  @override
  void initState() {
    super.initState();
    _loadParties();
    _tabController = TabController(length: 3, vsync: this);
    CloudSyncService().syncFinishedTrigger.addListener(_onCloudSync);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_onCloudSync);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _onCloudSync() async {
    await _loadParties();
    if (_selectedParty != null && mounted) {
      await _loadStatement(_selectedParty!['id'] as int);
    }
  }

  Future<void> _loadParties() async {
    final businessId = await UserDao.getActiveBusinessId();
    final data = await _partyDao.fetchAll(businessId);
    if (!mounted) return;
    setState(() {
      _allParties = data;
      _applyPartyFilter();
    });
  }

  void _applyPartyFilter() {
    final lower = _searchQuery.toLowerCase();
    _filteredParties = _allParties.where((p) {
      if (_partyTypeFilter != null && p['type'] != _partyTypeFilter) {
        return false;
      }
      if (lower.isEmpty) return true;
      final name = p['name']?.toString().toLowerCase() ?? '';
      final phone = p['phone']?.toString().toLowerCase() ?? '';
      final id = p['id']?.toString().toLowerCase() ?? '';
      return name.contains(lower) || phone.contains(lower) || id.contains(lower);
    }).toList();
  }

  String formatDateTime(String? isoString) {
    if (isoString == null || isoString.trim().isEmpty) return '-';
    final dateTime = DateTime.tryParse(isoString)?.toLocal();
    if (dateTime == null) return isoString;

    final date = DateFormat('dd MMM yyyy').format(dateTime);
    final time = DateFormat('hh:mm a').format(dateTime);

    return '$date  |  $time';
  }

  void _searchParty(String query) {
    setState(() {
      _searchQuery = query;
      _applyPartyFilter();
    });
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDateRange: (_startDate != null && _endDate != null)
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );
    if (picked != null && _selectedParty != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      await _loadStatement(_selectedParty!['id'] as int);
    }
  }

  Future<void> _clearDateRange() async {
    if (_startDate == null && _endDate == null) return;
    setState(() {
      _startDate = null;
      _endDate = null;
    });
    if (_selectedParty != null) {
      await _loadStatement(_selectedParty!['id'] as int);
    }
  }

  Future<void> _loadStatement(int partyId) async {
    if (_selectedParty == null) return;
    setState(() => _loading = true);

    final statement = await TransactionDao.buildFullPartyStatement(
      party: _selectedParty!,
      startDate: _startDate,
      endDate: _endDate,
    );

    if (!mounted) return;
    setState(() {
      _statementData = statement;
      _ledgerRows =
          List<Map<String, dynamic>>.from(statement['ledger_rows'] as List);
      _invoices =
          List<Map<String, dynamic>>.from(statement['invoices'] as List);
      _payments =
          List<Map<String, dynamic>>.from(statement['payments'] as List);
      openingBalance =
          (statement['opening_balance'] as num?)?.toDouble() ?? 0.0;
      totalDebit = (statement['total_debit'] as num?)?.toDouble() ?? 0.0;
      totalCredit = (statement['total_credit'] as num?)?.toDouble() ?? 0.0;
      closingBalance =
          (statement['closing_balance'] as num?)?.toDouble() ?? 0.0;
      primaryBillsTotal =
          (statement['period_primary_bills'] as num?)?.toDouble() ?? 0.0;
      paymentsTotal =
          (statement['period_payments'] as num?)?.toDouble() ?? 0.0;
      returnsTotal =
          (statement['period_returns'] as num?)?.toDouble() ?? 0.0;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= 900;
        final bool isMobile = width < 700;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    _selectedParty != null
                        ? _selectedParty!['name']
                        : 'Party Statement',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                  leading: isMobile && _selectedParty != null
                      ? IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () =>
                              setState(() => _selectedParty = null),
                        )
                      : Builder(
                          builder: (context) => IconButton(
                            icon: const Icon(Icons.menu),
                            onPressed: () => Scaffold.of(context).openDrawer(),
                          ),
                        ),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.partyStatementReport),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.partyStatementReport),
              Expanded(
                child: Column(
                  children: [
                    if (showSidebar)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: PageHeader(
                          onBack: () => Navigator.pop(context),
                          title: AppLocalizations.of(context)?.partyStatement ??
                              'Party Statement',
                          actions: [
                            AppButton(
                              text: 'All',
                              variant: _partyTypeFilter == null
                                  ? AppButtonVariant.filled
                                  : AppButtonVariant.outline,
                              onPressed: () => _filterByType(null),
                            ),
                            const SizedBox(width: 8),
                            AppButton(
                              text: AppLocalizations.of(context)?.customers ??
                                  'Customers',
                              variant: _partyTypeFilter == 'customer'
                                  ? AppButtonVariant.filled
                                  : AppButtonVariant.outline,
                              onPressed: () => _filterByType('customer'),
                            ),
                            const SizedBox(width: 8),
                            AppButton(
                              text: AppLocalizations.of(context)?.suppliers ??
                                  'Suppliers',
                              variant: _partyTypeFilter == 'supplier'
                                  ? AppButtonVariant.filled
                                  : AppButtonVariant.outline,
                              onPressed: () => _filterByType('supplier'),
                            ),
                          ],
                        ),
                      ),
                    if (isMobile && _selectedParty == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                text: 'All',
                                variant: _partyTypeFilter == null
                                    ? AppButtonVariant.filled
                                    : AppButtonVariant.outline,
                                onPressed: () => _filterByType(null),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: AppButton(
                                text: AppLocalizations.of(context)?.customers ??
                                    'Customers',
                                variant: _partyTypeFilter == 'customer'
                                    ? AppButtonVariant.filled
                                    : AppButtonVariant.outline,
                                onPressed: () => _filterByType('customer'),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: AppButton(
                                text: AppLocalizations.of(context)?.suppliers ??
                                    'Suppliers',
                                variant: _partyTypeFilter == 'supplier'
                                    ? AppButtonVariant.filled
                                    : AppButtonVariant.outline,
                                onPressed: () => _filterByType('supplier'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: isMobile
                          ? (_selectedParty == null
                              ? _buildPartyList(width)
                              : _buildStatementView(width))
                          : Row(
                              children: [
                                SizedBox(
                                  width: 270,
                                  child: _buildPartyList(270),
                                ),
                                const VerticalDivider(width: 1),
                                Expanded(
                                  child: _selectedParty == null
                                      ? Center(
                                          child: Text(
                                            AppLocalizations.of(context)
                                                    ?.selectAPartyToViewStatement ??
                                                'Select a party to view statement',
                                          ),
                                        )
                                      : _buildStatementView(
                                          width - 270 - (showSidebar ? 240 : 0),
                                        ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _filterByType(String? type) {
    setState(() {
      _partyTypeFilter = type;
      _applyPartyFilter();
      _selectedParty = null;
      _statementData = null;
      _ledgerRows = [];
      _invoices = [];
      _payments = [];
    });
  }

  Widget _buildPartyList(double width) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: AppTextField(
            helperText: 'Search customer or supplier...',
            prefixIcon: const Icon(Icons.search),
            onChanged: _searchParty,
            label: '',
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _filteredParties.length,
            itemBuilder: (_, i) {
              final party = _filteredParties[i];
              final isSelected = _selectedParty?['id'] == party['id'];
              final bool pIsCustomer = party['type'] == 'customer';

              return ListTile(
                title: Text(
                  party['name'] ?? '',
                  style: TextStyle(
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                subtitle: Text(
                  pIsCustomer ? 'Customer' : 'Supplier',
                  style: TextStyle(
                    fontSize: 12,
                    color: pIsCustomer
                        ? Colors.blue.shade700
                        : Colors.orange.shade800,
                  ),
                ),
                selected: isSelected,
                selectedTileColor:
                    const Color(0xFF1152D4).withValues(alpha: 0.06),
                selectedColor: const Color(0xFF1152D4),
                trailing: const Icon(Icons.chevron_right, size: 16),
                onTap: () {
                  setState(() {
                    _selectedParty = party;
                  });
                  _loadStatement(party['id'] as int);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatementView(double width) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final isSmall = width < 680;
    final loc = AppLocalizations.of(context);

    return Column(
      children: [
        _statementSummaryCard(isSmall),
        const Divider(height: 1),
        TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF1152D4),
          labelColor: const Color(0xFF1152D4),
          unselectedLabelColor: Colors.black54,
          tabs: [
            Tab(
              text: 'All Transactions (${_ledgerRows.length})',
            ),
            Tab(
              text: _isCustomer
                  ? '${loc?.invoices ?? "Sales"} (${_invoices.length})'
                  : 'Purchases (${_invoices.length})',
            ),
            Tab(
              text: '${loc?.payments ?? "Payments"} (${_payments.length})',
            ),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildAllTransactionsLedger(isSmall),
              _buildInvoices(isSmall),
              _buildPayments(isSmall),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statementSummaryCard(bool isSmall) {
    final dateFmt = DateFormat('dd-MM-yyyy');
    final bool hasDateFilter = _startDate != null || _endDate != null;

    String balanceTitle;
    Color balanceColor;
    if (closingBalance.abs() < 0.005) {
      balanceTitle = 'Closing Balance (Settled)';
      balanceColor = Colors.blueGrey;
    } else if (_isCustomer) {
      balanceTitle =
          closingBalance > 0 ? 'Receivable Balance' : 'Advance Credit';
      balanceColor =
          closingBalance > 0 ? Colors.green.shade700 : Colors.red.shade700;
    } else {
      balanceTitle = closingBalance > 0 ? 'Payable Balance' : 'Advance Paid';
      balanceColor =
          closingBalance > 0 ? Colors.red.shade700 : Colors.green.shade700;
    }

    return AppCard(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header: Party title + Type badge + Date Range filter
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _selectedParty?['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _isCustomer
                          ? Colors.blue.shade50
                          : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _isCustomer
                            ? Colors.blue.shade200
                            : Colors.orange.shade200,
                      ),
                    ),
                    child: Text(
                      _isCustomer
                          ? 'Customer Balance Detail'
                          : 'Supplier Balance Detail',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _isCustomer
                            ? Colors.blue.shade800
                            : Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDateRange,
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text(
                      hasDateFilter
                          ? '${_startDate != null ? dateFmt.format(_startDate!) : "Start"} - ${_endDate != null ? dateFmt.format(_endDate!) : "Now"}'
                          : 'All Dates',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (hasDateFilter) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Clear Date Filter',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _clearDateRange,
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),

          if (openingBalance.abs() > 0.0001 || hasDateFilter) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  hasDateFilter ? 'Opening Balance (B/F)' : 'Opening Balance',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                Text(
                  'Rs ${CurrencyFormatter.format(openingBalance)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isCustomer
                          ? 'Total Sales (Debit)'
                          : 'Total Purchases (Debit)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalDebit)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (returnsTotal > 0.009)
                      Text(
                        'Returns: Rs ${CurrencyFormatter.format(returnsTotal)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.deepOrange,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _isCustomer
                          ? 'Received / Credits'
                          : 'Paid / Credits',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalCredit)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: _isCustomer
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      balanceTitle,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(closingBalance.abs())}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: balanceColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: AppLocalizations.of(context)?.downloadPdf ??
                      'Preview / Download PDF',
                  icon: Icons.picture_as_pdf,
                  onPressed: () {
                    PdfService.generateFullStatementPdf(
                      party: _selectedParty!,
                      statementData: _statementData,
                      startDate: _startDate,
                      endDate: _endDate,
                      context: context,
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  text: AppLocalizations.of(context)?.share ?? 'Share PDF',
                  icon: Icons.share,
                  variant: AppButtonVariant.outline,
                  onPressed: () {
                    PdfService.generateFullStatementPdf(
                      party: _selectedParty!,
                      statementData: _statementData,
                      startDate: _startDate,
                      endDate: _endDate,
                      share: true,
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _printLedgerRow(Map<String, dynamic> row) async {
    if (_selectedParty == null) return;
    final String kind = row['entry_kind']?.toString() ?? '';
    if (kind == 'opening') return;

    final rawEntry = row['raw_entry'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(row['raw_entry'] as Map<String, dynamic>)
        : <String, dynamic>{};

    if (kind == 'payment' || kind == 'refund' || rawEntry['entry_type'] == 'cash') {
      await PdfService.generatePaymentPdf(
        party: _selectedParty!,
        payment: rawEntry,
        context: context,
      );
    } else if (rawEntry['id'] != null) {
      final navContext = context;
      final items =
          await TransactionDao.fetchBillItems((rawEntry['id'] as num).toInt());
      if (!navContext.mounted) return;
      await PdfService.generateInvoicePdf(
        party: _selectedParty!,
        invoice: rawEntry,
        items: items,
        context: navContext,
      );
    }
  }

  Color _typeBadgeColor(String kind) {
    switch (kind) {
      case 'opening':
        return Colors.blueGrey;
      case 'invoice':
        return const Color(0xFF1152D4);
      case 'payment':
        return Colors.green.shade700;
      case 'return':
        return Colors.deepOrange;
      case 'contra':
        return Colors.purple.shade700;
      case 'refund':
        return Colors.amber.shade900;
      default:
        return Colors.blueGrey;
    }
  }

  Widget _buildAllTransactionsLedger(bool isSmall) {
    if (_ledgerRows.isEmpty) {
      return const Center(
        child: Text('No transactions recorded for this party.'),
      );
    }

    if (isSmall) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _ledgerRows.length,
        itemBuilder: (_, i) {
          final row = _ledgerRows[i];
          final String kind = row['entry_kind']?.toString() ?? '';
          final String typeLabel = row['type_label']?.toString() ?? '';
          final String dateStr = row['date_str']?.toString() ?? '';
          final String numStr = row['num_str']?.toString() ?? '-';
          final String details = row['details']?.toString() ?? '';
          final double dr = (row['debit'] as num?)?.toDouble() ?? 0.0;
          final double cr = (row['credit'] as num?)?.toDouble() ?? 0.0;
          final double amt = (row['amount'] as num?)?.toDouble() ?? 0.0;
          final double bal = (row['balance'] as num?)?.toDouble() ?? 0.0;
          final badgeColor = _typeBadgeColor(kind);

          return AppCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            typeLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        if (numStr != '-' && numStr.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            'Num: $numStr',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          dateStr,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        if (kind != 'opening') ...[
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            tooltip: (kind == 'payment' || kind == 'refund')
                                ? 'Print Payment Slip'
                                : 'Print Invoice',
                            icon: const Icon(
                              Icons.print_rounded,
                              size: 18,
                              color: Color(0xFF1152D4),
                            ),
                            onPressed: () => _printLedgerRow(row),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  details,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (dr > 0.0001)
                      Text(
                        'Debit: Rs ${CurrencyFormatter.format(dr)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (cr > 0.0001)
                      Text(
                        'Credit: Rs ${CurrencyFormatter.format(cr)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.green.shade700,
                        ),
                      )
                    else
                      Text(
                        'Amount: Rs ${CurrencyFormatter.format(amt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    Text(
                      'Balance: Rs ${CurrencyFormatter.format(bal)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    // Desktop / Wide: Clean QuickBooks-style Customer / Supplier Balance Detail Table
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 860),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(Colors.grey.shade100),
              columnSpacing: 18,
              dataRowMinHeight: 42,
              dataRowMaxHeight: double.infinity,
              columns: [
                const DataColumn(
                  label: Text(
                    'Type',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Date',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Num',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Details',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  numeric: true,
                  label: Text(
                    'Debit',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  numeric: true,
                  label: Text(
                    'Credit',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  numeric: true,
                  label: Text(
                    'Amount',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  numeric: true,
                  label: Text(
                    'Balance',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const DataColumn(
                  label: Text(
                    'Print',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              rows: _ledgerRows.map((row) {
                final String kind = row['entry_kind']?.toString() ?? '';
                final String typeLabel = row['type_label']?.toString() ?? '';
                final String dateStr = row['date_str']?.toString() ?? '';
                final String numStr = row['num_str']?.toString() ?? '-';
                final String details = row['details']?.toString() ?? '';
                final double dr = (row['debit'] as num?)?.toDouble() ?? 0.0;
                final double cr = (row['credit'] as num?)?.toDouble() ?? 0.0;
                final double amt = (row['amount'] as num?)?.toDouble() ?? 0.0;
                final double bal = (row['balance'] as num?)?.toDouble() ?? 0.0;
                final badgeColor = _typeBadgeColor(kind);

                return DataRow(
                  cells: [
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          typeLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        dateStr,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    DataCell(
                      Text(
                        numStr,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            details,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        dr > 0.0001 ? CurrencyFormatter.format(dr) : '',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    DataCell(
                      Text(
                        cr > 0.0001 ? CurrencyFormatter.format(cr) : '',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.green.shade800,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        amt < -0.0001
                            ? '-${CurrencyFormatter.format(amt.abs())}'
                            : CurrencyFormatter.format(amt),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: amt < -0.0001
                              ? Colors.green.shade800
                              : Colors.black87,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        bal < -0.0001
                            ? '-${CurrencyFormatter.format(bal.abs())}'
                            : CurrencyFormatter.format(bal),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    DataCell(
                      kind == 'opening'
                          ? const Text(
                              '-',
                              style: TextStyle(color: Colors.grey),
                            )
                          : IconButton(
                              tooltip: (kind == 'payment' || kind == 'refund')
                                  ? 'Print Payment Slip'
                                  : 'Print Invoice',
                              icon: const Icon(
                                Icons.print_rounded,
                                size: 19,
                                color: Color(0xFF1152D4),
                              ),
                              onPressed: () => _printLedgerRow(row),
                            ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInvoices(bool isSmall) {
    final loc = AppLocalizations.of(context);
    if (_invoices.isEmpty) {
      return Center(
        child: Text(
          _isCustomer
              ? (loc?.noInvoicesFound ?? 'No sales / invoices found')
              : 'No purchase bills found',
        ),
      );
    }

    return ListView.builder(
      itemCount: _invoices.length,
      itemBuilder: (_, i) {
        final tx = _invoices[i];
        final isReturn = (tx['is_return'] as num?)?.toInt() == 1 ||
            (tx['bill_no']?.toString().startsWith('RET-') ?? false);
        final String txType =
            (tx['type']?.toString().toLowerCase() ?? 'sale');
        final double totalVal = (tx['total'] as num?)?.toDouble() ?? 0.0;
        final double prevBal =
            (tx['previous_balance'] as num?)?.toDouble() ?? 0.0;
        final double curBal =
            (tx['current_balance'] as num?)?.toDouble() ?? 0.0;

        String titlePrefix;
        if (isReturn) {
          titlePrefix = txType == 'sale' ? 'Sale Return' : 'Purchase Return';
        } else {
          titlePrefix = txType == 'sale' ? 'Invoice' : 'Purchase Bill';
        }

        final preloadedItems = (tx['items'] is List)
            ? List<Map<String, dynamic>>.from(tx['items'] as List)
            : null;

        return AppCard(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ExpansionTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    '$titlePrefix #${tx['bill_no'] ?? tx['id'] ?? '-'}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  '${isReturn ? "- " : ""}Rs ${CurrencyFormatter.format(totalVal)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isReturn ? Colors.deepOrange : const Color(0xFF1152D4),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Print Invoice',
                  icon: const Icon(
                    Icons.print_rounded,
                    size: 19,
                    color: Color(0xFF1152D4),
                  ),
                  onPressed: () async {
                    final navContext = context;
                    final items = await TransactionDao.fetchBillItems(tx['id']);
                    if (!navContext.mounted) return;
                    await PdfService.generateInvoicePdf(
                      party: _selectedParty!,
                      invoice: tx,
                      items: items,
                      context: navContext,
                    );
                  },
                ),
                if (isReturn) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.deepOrange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'RETURN',
                      style: TextStyle(
                        color: Colors.deepOrange,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Date: ${formatDateTime(tx['created_at']?.toString())}\n'
                'Prev Balance: Rs ${CurrencyFormatter.format(prevBal)}  →  Balance After: Rs ${CurrencyFormatter.format(curBal)}',
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Builder(
                      builder: (context) {
                        if (preloadedItems != null &&
                            preloadedItems.isNotEmpty) {
                          return _renderInvoiceItemsList(
                            preloadedItems,
                            isSmall,
                          );
                        }
                        return FutureBuilder<List<Map<String, dynamic>>>(
                          future: TransactionDao.fetchBillItems(tx['id'] as int),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) {
                              return const LinearProgressIndicator();
                            }
                            return _renderInvoiceItemsList(
                              snapshot.data!,
                              isSmall,
                            );
                          },
                        );
                      },
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          onPressed: () async {
                            final items =
                                await TransactionDao.fetchBillItems(tx['id']);
                            await PdfService.generateInvoicePdf(
                              party: _selectedParty!,
                              invoice: tx,
                              items: items,
                              share: true,
                            );
                          },
                          icon: const Icon(
                            Icons.share,
                            size: 16,
                            color: Color(0xFF1152D4),
                          ),
                          tooltip: loc?.shareInvoicePdf ?? 'Share Invoice PDF',
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () async {
                            final items =
                                await TransactionDao.fetchBillItems(tx['id']);
                            await WhatsAppHelper.shareInvoiceSummary(
                              invoice: tx,
                              items: items,
                              party: _selectedParty!,
                            );
                          },
                          icon: const Icon(
                            Icons.wechat,
                            size: 16,
                            color: Colors.green,
                          ),
                          tooltip: loc?.whatsAppTextSummary ??
                              'WhatsApp Text Summary',
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () async {
                            final navContext = context;
                            final items =
                                await TransactionDao.fetchBillItems(tx['id']);
                            if (!navContext.mounted) return;
                            await PdfService.generateInvoicePdf(
                              party: _selectedParty!,
                              invoice: tx,
                              items: items,
                              context: navContext,
                            );
                          },
                          icon: const Icon(Icons.print_rounded, size: 16),
                          label: Text(
                            _isCustomer ? 'Print Invoice' : 'Print Bill',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _renderInvoiceItemsList(
    List<Map<String, dynamic>> items,
    bool isSmall,
  ) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No item rows recorded on this bill.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
      );
    }

    if (isSmall) {
      return Column(
        children: items.map((item) {
          final qty = (item['quantity'] as num).toDouble();
          final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
          final price = (item['price'] as num).toDouble();
          final bUnit = item['base_unit']?.toString() ?? '';
          final sUnit = item['sale_unit']?.toString() ?? '';
          final hasConv = (qty - bQty).abs() > 0.001;

          return Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item['product_name']?.toString() ?? 'Item',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(qty * price)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? " (${qty.toStringAsFixed(2)} $sUnit)" : ""} x Rs ${CurrencyFormatter.format(price)}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    return AppPaginatedTable<Map<String, dynamic>>(
      items: items,
      columns: [
        DataColumn(
          label: Text(AppLocalizations.of(context)?.product ?? 'Product'),
        ),
        DataColumn(
          label: Text(AppLocalizations.of(context)?.qty ?? 'Qty'),
        ),
        DataColumn(
          label: Text(AppLocalizations.of(context)?.unitPrice ?? 'Unit Price'),
        ),
        DataColumn(
          label: Text(AppLocalizations.of(context)?.total ?? 'Total'),
        ),
      ],
      buildRow: (item) {
        final qty = (item['quantity'] as num).toDouble();
        final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
        final price = (item['price'] as num).toDouble();
        final bUnit = item['base_unit']?.toString() ?? '';
        final sUnit = item['sale_unit']?.toString() ?? '';
        final hasConv = (qty - bQty).abs() > 0.001;
        final total = qty * price;

        return DataRow(
          cells: [
            DataCell(Text(item['product_name']?.toString() ?? 'Item')),
            DataCell(
              Text(
                '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}',
              ),
            ),
            DataCell(Text(CurrencyFormatter.format(price))),
            DataCell(Text(CurrencyFormatter.format(total))),
          ],
        );
      },
    );
  }

  Widget _buildPayments(bool isSmall) {
    final loc = AppLocalizations.of(context);
    if (_payments.isEmpty) {
      return Center(
        child: Text(loc?.noPaymentsFound ?? 'No payments found'),
      );
    }

    return ListView.builder(
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final pay = _payments[i];
        final double amt = (pay['total'] as num?)?.toDouble() ?? 0.0;
        final double prevBal =
            (pay['previous_balance'] as num?)?.toDouble() ?? 0.0;
        final double curBal =
            (pay['current_balance'] as num?)?.toDouble() ?? 0.0;
        final String ceType =
            (pay['type']?.toString().toLowerCase() ?? (_isCustomer ? 'in' : 'out'));
        final bool isMoneyIn = ceType == 'in';
        final String actionVerb = isMoneyIn ? 'Received' : 'Paid';
        final String formattedDetails =
            pay['formatted_details']?.toString() ?? '';

        return AppCard(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$actionVerb: Rs ${CurrencyFormatter.format(amt)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                ),
                Text(
                  formatDateTime(
                    (pay['payment_date'] ?? pay['created_at'])?.toString(),
                  ),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (formattedDetails.isNotEmpty) ...[
                    Text(
                      formattedDetails,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black87,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Divider(height: 12),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc?.previousBalanceColon ?? 'Previous Balance:'),
                      Text('Rs ${CurrencyFormatter.format(prevBal)}'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc?.balanceLeftColon ?? 'Balance After:'),
                      Text(
                        'Rs ${CurrencyFormatter.format(curBal)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Share Receipt PDF',
                  icon: const Icon(Icons.share, color: Color(0xFF1152D4)),
                  onPressed: () {
                    PdfService.generatePaymentPdf(
                      party: _selectedParty!,
                      payment: pay,
                      share: true,
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Print Payment Slip',
                  icon: const Icon(
                    Icons.print_rounded,
                    color: Color(0xFF1152D4),
                  ),
                  onPressed: () {
                    PdfService.generatePaymentPdf(
                      party: _selectedParty!,
                      payment: pay,
                      context: context,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
