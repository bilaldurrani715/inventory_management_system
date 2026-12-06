import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/core/utils/whatsapp_helper.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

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

  Map<String, dynamic>? _selectedParty;
  final List<Map<String, dynamic>> _transactions = [];

  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _payments = [];

  double totalDebit = 0;
  double totalCredit = 0;
  double openingBalance = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadParties();
    _tabController = TabController(length: 2, vsync: this);
    CloudSyncService().syncFinishedTrigger.addListener(_loadParties);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadParties);
    _tabController.dispose();
    super.dispose();
  }


  Future<void> _loadParties() async {
    final businessId = await UserDao.getActiveBusinessId();
    final data = await _partyDao.fetchAll(businessId);
    setState(() {
      _allParties = data;
      _filteredParties = data;
    });
  }

  String formatDateTime(String isoString) {
    final dateTime = DateTime.parse(isoString);

    final date = DateFormat('dd MMM yyyy').format(dateTime);
    final time = DateFormat('hh:mm a').format(dateTime);

    return '$date  |  $time';
  }

  void _searchParty(String query) {
    final lower = query.toLowerCase();
    setState(() {
      _filteredParties = _allParties
          .where((p) {
            final name = p['name'].toString().toLowerCase();
            final id = p['id'].toString().toLowerCase();
            return name.contains(lower) || id.contains(lower);
          })
          .toList();
    });
  }

  Future<void> _loadStatement(int partyId) async {
    if (_selectedParty == null) return;
    setState(() => _loading = true);

    final partyType = _selectedParty!['type'] as String;

    double totalInvoiceAmount = 0;
    double totalPaidAmount = 0;
    double runningBalance = 0;

    final rawEntries = await TransactionDao.fetchPartyLedger(
      partyId: partyId,
      partyType: partyType,
    );

    // 🔥 Calculate running balance from OLD to NEW
    final entries = rawEntries.reversed.toList();

    final List<Map<String, dynamic>> invoices = [];
    final List<Map<String, dynamic>> payments = [];
    double _localOpeningBalance = 0;

    for (final row in entries) {
      final entry = Map<String, dynamic>.from(row);

      final amount = (entry['total'] as num?)?.toDouble() ?? 0.0;
      
      if (entry['bill_no'] == 'Opening Balance' && entry['entry_type'] == 'transaction') {
        _localOpeningBalance = amount;
        runningBalance += amount;
        continue;
      }

      if (entry['entry_type'] == 'transaction') {
        final isReturn = (entry['is_return'] as num?)?.toInt() == 1 ||
            (entry['bill_no']?.toString().startsWith('RET-') ?? false);
        final items = await TransactionDao.fetchInvoiceItemsFromBatch(
          entry['id'] as int,
        );

        entry['items'] = items;
        entry['previous_balance'] = runningBalance;
        entry['is_return'] = isReturn ? 1 : 0;

        invoices.add(entry);

        if (isReturn) {
          totalInvoiceAmount -= amount;
          runningBalance -= amount;
        } else {
          totalInvoiceAmount += amount;
          runningBalance += amount;
        }

        entry['current_balance'] = runningBalance;
      } else {
        entry['previous_balance'] = runningBalance;
        payments.add(entry);
        totalPaidAmount += amount;

        runningBalance -= amount;
        entry['current_balance'] = runningBalance;
      }

      entry['running_balance'] = runningBalance;
    }

    if (!mounted) return;
    setState(() {
      // 🚀 Show NEWEST at the top
      _invoices = invoices.reversed.toList();
      _payments = payments.reversed.toList();
      totalDebit = totalInvoiceAmount;
      totalCredit = totalPaidAmount;
      openingBalance = _localOpeningBalance;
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
                          title: AppLocalizations.of(context)?.partyStatement ?? 'Party Statement',
                          actions: [
                            AppButton(
                              text: AppLocalizations.of(context)?.customers ?? 'Customers',
                              variant: AppButtonVariant.outline,
                              onPressed: () => _filterByType('customer'),
                            ),
                            const SizedBox(width: 8),
                            AppButton(
                              text: AppLocalizations.of(context)?.suppliers ?? 'Suppliers',
                              variant: AppButtonVariant.outline,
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
                                text: AppLocalizations.of(context)?.customers ?? 'Customers',
                                variant: AppButtonVariant.outline,
                                onPressed: () => _filterByType('customer'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: AppButton(
                                text: AppLocalizations.of(context)?.suppliers ?? 'Suppliers',
                                variant: AppButtonVariant.outline,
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
                                  width: 280,
                                  child: _buildPartyList(280),
                                ),
                                const VerticalDivider(width: 1),
                                Expanded(
                                  child: _selectedParty == null
                                      ? Center(
                                          child: Text(
                                            AppLocalizations.of(context)?.selectAPartyToViewStatement ?? "Select a party to view statement",
                                          ),
                                        )
                                      : _buildStatementView(width - 280),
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

  void _filterByType(String type) {
    setState(() {
      _filteredParties = _allParties.where((p) => p['type'] == type).toList();
      _selectedParty = null;
      _transactions.clear();
    });
  }

  Widget _buildPartyList(double width) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: AppTextField(
            helperText: 'Search party...',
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

              return ListTile(
                title: Text(
                  party['name'],
                  style: TextStyle(
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                subtitle: Text(
                  party['type'] == 'customer' ? "Customer" : "Supplier",
                ),
                selected: isSelected,
                selectedTileColor: const Color(
                  0xFF1152D4,
                ).withValues(alpha: 0.05),
                selectedColor: const Color(0xFF1152D4),
                trailing: const Icon(Icons.chevron_right, size: 16),
                onTap: () {
                  setState(() {
                    _selectedParty = party;
                  });
                  _loadStatement(party['id']);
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

    final isSmall = width < 600;

    return Column(
      children: [
        _statementSummaryCard(isSmall),
        const Divider(height: 1),
        TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF1152D4),
          labelColor: Color(0xFF1152D4),
          unselectedLabelColor: Colors.black54,
          tabs: [
            Tab(text: AppLocalizations.of(context)?.invoices ?? "Invoices"),
            Tab(text: AppLocalizations.of(context)?.payments ?? "Payments"),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [_buildInvoices(isSmall), _buildPayments(isSmall)],
          ),
        ),
      ],
    );
  }

  Widget _statementSummaryCard(bool isSmall) {
    return AppCard(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (openingBalance > 0) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Opening Balance',
                  style: TextStyle(fontSize: 14, color: Colors.black54),
                ),
                Text(
                  'Rs ${CurrencyFormatter.format(openingBalance)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context)?.totalAmount ?? 'Total Amount',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalDebit)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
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
                      AppLocalizations.of(context)?.paid ?? 'Paid',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalCredit)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.green,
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
                      AppLocalizations.of(context)?.balance ?? 'Balance',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalDebit - totalCredit + openingBalance)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: (totalDebit - totalCredit + openingBalance) > 0
                            ? Colors.red
                            : Colors.blue,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: AppLocalizations.of(context)?.downloadPdf ?? "Download PDF",
                  icon: Icons.picture_as_pdf,
                  onPressed: () {
                    PdfService.generateFullStatementPdf(
                      party: _selectedParty!,
                      invoices: _invoices,
                      payments: _payments,
                      totalDebit: totalDebit,
                      totalCredit: totalCredit,
                      openingBalance: openingBalance,
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  text: AppLocalizations.of(context)?.share ?? "Share",
                  icon: Icons.share,
                  variant: AppButtonVariant.outline,
                  onPressed: () {
                    PdfService.generateFullStatementPdf(
                      party: _selectedParty!,
                      invoices: _invoices,
                      payments: _payments,
                      totalDebit: totalDebit,
                      totalCredit: totalCredit,
                      openingBalance: openingBalance,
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

  Widget _buildInvoices(bool isSmall) {
    final loc = AppLocalizations.of(context);
    if (_invoices.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context)?.noInvoicesFound ?? "No invoices found"));
    }

    return ListView.builder(
      itemCount: _invoices.length,
      itemBuilder: (_, i) {
        final tx = _invoices[i];
        final isReturn = (tx['is_return'] as num?)?.toInt() == 1 ||
            (tx['bill_no']?.toString().startsWith('RET-') ?? false);
        return AppCard(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ExpansionTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    isReturn
                        ? "Return #${tx['bill_no'] ?? '-'}"
                        : "Invoice #${tx['bill_no'] ?? '-'}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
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
            ),
            subtitle: Text(
              "Date: ${formatDateTime(tx['created_at'] as String)}\nTotal: ${isReturn ? '- ' : ''}Rs ${tx['total']}",
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    FutureBuilder(
                      future: TransactionDao.fetchBillItems(tx['id']),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const LinearProgressIndicator();
                        }

                        final items =
                            snapshot.data as List<Map<String, dynamic>>;
                        if (isSmall) {
                          return Column(
                            children: items.map((item) {
                              final qty = (item['quantity'] as num).toDouble();
                              final bQty =
                                  (item['base_quantity'] as num?)?.toDouble() ??
                                  qty;
                              final price = (item['price'] as num).toDouble();
                              final bUnit = item['base_unit']?.toString() ?? '';
                              final sUnit = item['sale_unit']?.toString() ?? '';
                              final hasConv = qty != bQty;

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          item['product_name'],
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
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
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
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
                            DataColumn(label: Text(AppLocalizations.of(context)?.product ?? "Product")),
                            DataColumn(label: Text(AppLocalizations.of(context)?.qty ?? "Qty")),
                            DataColumn(label: Text(AppLocalizations.of(context)?.unitPrice ?? "Unit Price")),
                            DataColumn(label: Text(AppLocalizations.of(context)?.total ?? "Total")),
                          ],
                          buildRow: (item) {
                            final qty = (item['quantity'] as num).toDouble();
                            final bQty =
                                (item['base_quantity'] as num?)?.toDouble() ??
                                qty;
                            final price = (item['price'] as num).toDouble();
                            final bUnit = item['base_unit']?.toString() ?? '';
                            final sUnit = item['sale_unit']?.toString() ?? '';
                            final hasConv = qty != bQty;
                            final total = qty * price;

                            return DataRow(
                              cells: [
                                DataCell(Text(item['product_name'])),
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
                      },
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          onPressed: () async {
                            final items = await TransactionDao.fetchBillItems(
                              tx['id'],
                            );
                            await PdfService.generateInvoicePdf(
                              party: _selectedParty!,
                              invoice: tx,
                              items: items,
                              share: true, // Trigger share sheet
                            );
                          },
                          icon: const Icon(
                            Icons.share,
                            size: 16,
                            color: Color(0xFF1152D4),
                          ),
                          tooltip: loc?.shareInvoicePdf ?? "Share Invoice PDF",
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () async {
                            final items = await TransactionDao.fetchBillItems(tx['id']);
                            await WhatsAppHelper.shareInvoiceSummary(
                              invoice: tx,
                              items: items,
                              party: _selectedParty!,
                            );
                          },
                          icon: const Icon(
                            Icons.wechat, // Using an icon representing chat/WhatsApp
                            size: 16,
                            color: Colors.green,
                          ),
                          tooltip: loc?.whatsAppTextSummary ?? "WhatsApp Text Summary",
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () async {
                            final items = await TransactionDao.fetchBillItems(
                              tx['id'],
                            );
                            if (!context.mounted) return;
                            await PdfService.generateInvoicePdf(
                              party: _selectedParty!,
                              invoice: tx,
                              items: items,
                              context: context,
                            );
                          },
                          icon: const Icon(Icons.picture_as_pdf, size: 16),
                          label: Text(AppLocalizations.of(context)?.invoicePdf ?? "Invoice PDF"),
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

  Widget _buildPayments(bool isSmall) {
    final loc = AppLocalizations.of(context);
    if (_payments.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context)?.noPaymentsFound ?? "No payments found"));
    }

    return ListView.builder(
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final pay = _payments[i];
        final isBank = pay['payment_type'] == 'bank';

        return AppCard(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Received: Rs ${pay['total']}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
                Text(
                  formatDateTime((pay['payment_date'] ?? pay['created_at']) as String),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc?.previousBalanceColon ?? "Previous Balance:"),
                      Text("Rs ${pay['previous_balance'] ?? 0}"),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc?.balanceLeftColon ?? "Balance Left:"),
                      Text("Rs ${pay['current_balance'] ?? 0}", style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  if (pay['bill_no'] != null && pay['bill_no'] != '-') ...[
                    const Divider(height: 12),
                    Text("${loc?.againstBillNo ?? "Against Bill #"} ${pay['bill_no']}"),
                  ],
                  if (isBank) ...[
                    const Divider(height: 12),
                    Text(
                      "Bank: ${pay['bank_name'] ?? '-'} | Ref: ${pay['transaction_ref'] ?? '-'}",
                    ),
                  ],
                ],
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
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
                  icon: const Icon(
                    Icons.picture_as_pdf,
                    color: Color(0xFF1152D4),
                  ),
                  onPressed: () {
                    PdfService.generatePaymentPdf(
                      party: _selectedParty!,
                      payment: pay,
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
