import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:intl/intl.dart';

class PartyStatementScreen extends StatefulWidget {
  const PartyStatementScreen({super.key});

  @override
  State<PartyStatementScreen> createState() => _PartyStatementScreenState();
}

class _PartyStatementScreenState extends State<PartyStatementScreen>
    with SingleTickerProviderStateMixin {
  final PartyDao _partyDao = PartyDao();
  final TransactionDao _transactionDao = TransactionDao();

  late TabController _tabController;

  List<Map<String, dynamic>> _allParties = [];
  List<Map<String, dynamic>> _filteredParties = [];

  Map<String, dynamic>? _selectedParty;
  final List<Map<String, dynamic>> _transactions = [];

  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _payments = [];

  double totalDebit = 0;
  double totalCredit = 0;

  @override
  void initState() {
    super.initState();
    _loadParties();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadParties() async {
    final data = await _partyDao.fetchAll();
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
          .where((p) => p['name'].toString().toLowerCase().startsWith(lower))
          .toList();
    });
  }

  Future<void> _loadStatement(int partyId) async {
    if (_selectedParty == null) return;

    final partyType = _selectedParty!['type'] as String;

    double totalInvoiceAmount = 0;
    double totalPaidAmount = 0;
    double runningBalance = 0;

    final entries = await _transactionDao.fetchPartyLedger(
      partyId: partyId,
      partyType: partyType,
    );

    final List<Map<String, dynamic>> invoices = [];
    final List<Map<String, dynamic>> payments = [];

    for (final row in entries) {
      final entry = Map<String, dynamic>.from(row);

      final amount =
          (entry['total'] as num?)?.toDouble() ?? 0.0;

      // ===============================
      // INVOICE ENTRY
      // ===============================
      if (entry['entry_type'] == 'transaction') {

        // 🔥 Fetch items via stock_batches
        final items = await _transactionDao
            .fetchInvoiceItemsFromBatch(entry['id'] as int);

        entry['items'] = items;

        invoices.add(entry);
        totalInvoiceAmount += amount;

        // Running balance
        runningBalance += amount;
      }

      // ===============================
      // PAYMENT ENTRY
      // ===============================
      else {

        payments.add(entry);
        totalPaidAmount += amount;

        runningBalance -= amount;
      }

      entry['running_balance'] = runningBalance;
    }

    print("Invoices: $invoices");
    print("Payments: $payments");

    setState(() {
      _invoices = invoices;
      _payments = payments;
      totalDebit = totalInvoiceAmount;
      totalCredit = totalPaidAmount;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final bool showSidebar = width >= 900;

    final remaining = totalDebit - totalCredit;

    return Scaffold(
      drawer: showSidebar
          ? null
          : const Sidebar(activeRoute: AppRoutes.partyStatementReport),

      body: Row(
        children: [
          // 🔹 SINGLE SIDEBAR (Controlled properly)
          if (showSidebar)
            const Sidebar(activeRoute: AppRoutes.partyStatementReport),

          Expanded(
            child: Column(
              children: [
                // 🔹 TOP HEADER WITH PARTY TYPE FILTER
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageHeader(
                        onBack: ()=> Navigator.pop(context),
                        title: 'Party Statement',
                        actions: [
                          AppButton(
                            text: 'Customers',
                            variant: AppButtonVariant.outline,
                            onPressed: () => _filterByType('customer'),
                          ),
                          const SizedBox(width: 8),
                          AppButton(
                            text: 'Suppliers',
                            variant: AppButtonVariant.outline,
                            onPressed: () => _filterByType('supplier'),
                          ),
                        ],
                      ),

                      if (_selectedParty != null) ...[
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerRight,
                          child: AppCard(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start, // 👈 IMPORTANT
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _selectedParty!['name'],
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium!
                                          .copyWith(fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    Text('Total: ${totalDebit.toStringAsFixed(2)}'),
                                    Text('Paid: ${totalCredit.toStringAsFixed(2)}'),
                                    Text(
                                      'Remaining: ${(totalDebit - totalCredit).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: (totalDebit - totalCredit) == 0
                                            ? Theme.of(context).colorScheme.primary
                                            : Theme.of(context).colorScheme.error,
                                      ),
                                    ),
                                  ],
                                ),

                                SizedBox(
                                  height: 40, // 👈 force consistent height
                                  child: AppButton(
                                    text: "Export Full Statement",
                                    onPressed: () {
                                      PdfService.generateFullStatementPdf(
                                        party: _selectedParty!,
                                        invoices: _invoices,
                                        payments: _payments,
                                        totalDebit: totalDebit,
                                        totalCredit: totalCredit,
                                      );
                                    },
                                  ),
                                ),
                              ],
                            )
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const Divider(height: 1),

                Expanded(
                  child: Row(
                    children: [
                      // 🔹 LEFT PANEL – PARTY LIST
                      SizedBox(
                        width: 280,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: AppTextField(
                                helperText: 'Search party...',
                                prefixIcon: Icon(Icons.search),
                                onChanged: _searchParty,
                                label: '',
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                itemCount: _filteredParties.length,
                                itemBuilder: (_, i) {
                                  final party = _filteredParties[i];

                                  return ListTile(
                                    title: Text(party['name']),
                                    subtitle: Text(
                                      party['type'] == 'customer'
                                          ? "Customer"
                                          : "Supplier",
                                    ),
                                    selected:
                                        _selectedParty?['id'] == party['id'],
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
                        ),
                      ),

                      const VerticalDivider(width: 1),

                      // 🔹 RIGHT PANEL – LEDGER
                      Expanded(
                        child: _selectedParty == null
                            ? const Center(
                          child: Text(
                            "Select a customer or supplier to view statement",
                            style: TextStyle(fontSize: 16),
                          ),
                        )
                            : Column(
                          children: [

                            TabBar(
                              controller: _tabController,
                              indicatorColor: Theme.of(context).colorScheme.primary,
                              labelColor: Theme.of(context).colorScheme.primary,
                              unselectedLabelColor:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                              tabs: const [
                                Tab(text: "Invoices"),
                                Tab(text: "Payments"),
                              ],
                            ),

                            Expanded(
                              child: TabBarView(
                                controller: _tabController,
                                children: [
                                  _buildInvoices(),
                                  _buildPayments(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Expanded(
                      //   child: _selectedParty == null
                      //       ? const Center(
                      //       child: Text("Select a party"))
                      //       : _buildLedgerView(remaining),
                      // ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _filterByType(String type) {
    setState(() {
      _filteredParties = _allParties.where((p) => p['type'] == type).toList();
      _selectedParty = null;
      _transactions.clear();
    });
  }

  Widget _buildLedgerView(double remaining) {
    return Column(
      children: [
        // 🔹 Balance Summary
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey.shade100,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Debit: $totalDebit"),
              Text("Credit: $totalCredit"),
              Text(
                "Balance: $remaining",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView.builder(
            itemCount: _transactions.length,
            itemBuilder: (_, i) {
              final tx = _transactions[i];
              final isCash = tx['entry_type'] == 'cash';

              if (isCash) {
                return Card(
                  color: Colors.blue.shade50,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.payments),
                    title: Text(
                      _selectedParty!['type'] == 'customer'
                          ? "Payment Received"
                          : "Payment Made",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "Date: ${tx['created_at']}\n"
                      "Amount: ${tx['total']}",
                    ),
                    trailing: Text(
                      "Balance: ${tx['running_balance']}",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              }

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: ListTile(
                  leading: Icon(
                    tx['type'] == 'sale'
                        ? Icons.arrow_upward
                        : Icons.arrow_downward,
                    color: tx['type'] == 'sale'
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    "Invoice #${tx['bill_no'] ?? '-'}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    "Date: ${tx['created_at']}\n"
                    "Amount: ${tx['total']}",
                  ),
                  trailing: Text(
                    "Balance: ${tx['running_balance']}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInvoices() {
    if (_invoices.isEmpty) {
      return const Center(
        child: Text(
          "No invoices found",
          style: TextStyle(fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      itemCount: _invoices.length,
      itemBuilder: (_, i) {
        final tx = _invoices[i];

        return Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      "Invoice #${tx['bill_no'] ?? '-'}",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Spacer(),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        icon: Icon(Icons.picture_as_pdf),
                        label: Text("Download PDF"),
                        onPressed: () async {
                          final items =
                          await _transactionDao.fetchBillItems(tx['id']);

                          await PdfService.generateInvoicePdf(
                            party: _selectedParty!,
                            invoice: tx,
                            items: items,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Text(
                  "Date: ${formatDateTime(tx['created_at'] as String)}",
                ),

                const SizedBox(height: 12),

                FutureBuilder(
                  future: _transactionDao.fetchBillItems(tx['id']),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const CircularProgressIndicator();
                    }

                    final items = snapshot.data as List<Map<String, dynamic>>;

                    return AppPaginatedTable<Map<String, dynamic>>(
                      items: items,
                      columns: const [
                        DataColumn(label: Text("Product")),
                        DataColumn(label: Text("Qty")),
                        DataColumn(label: Text("Unit Price")),
                        DataColumn(label: Text("Total")),
                      ],
                      buildRow: (item) {
                        final qty = (item['quantity'] as num).toDouble();
                        final price = (item['price'] as num).toDouble();
                        final total = qty * price;
                        
                        final sUnit = (item['sale_unit']?.toString() ?? '').trim();
                        final bUnit = (item['base_unit']?.toString() ?? '').trim();
                        final unit = sUnit.isEmpty ? bUnit : sUnit;

                        return DataRow(
                          cells: [
                            DataCell(Text(item['product_name'])),
                            DataCell(Text('${qty.toStringAsFixed(2)} $unit')),
                            DataCell(Text(price.toString())),
                            DataCell(Text(total.toString())),
                          ],
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 8),

                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    "Invoice Total: ${tx['total']}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPayments() {

    if (_payments.isEmpty) {
      return const Center(
        child: Text(
          "No payments found",
          style: TextStyle(fontSize: 16),
        ),
      );
    }
    return ListView.builder(
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final pay = _payments[i];

        return Card(
          margin: const EdgeInsets.all(12),
          child: ListTile(
            title: Row(
              children: [
                Text(
                  "Payment Against Bill #${pay['bill_no'] ?? '-'}",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    icon: Icon(Icons.picture_as_pdf),
                    label: Text("Download PDF"),
                    onPressed: () {
                      PdfService.generatePaymentPdf(
                        party: _selectedParty!,
                        payment: pay,
                      );
                    },
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Text(
                  "Payment Date: ${formatDateTime(
                      (pay['payment_date'] ?? pay['created_at']) as String
                  )}",
                ),

                Text("Amount: ${pay['total']}"),

                const SizedBox(height: 4),

                Text(
                  "Type: ${pay['payment_type'] == 'bank' ? 'Bank' : 'Cash'}",
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),

                if (pay['payment_type'] == 'bank') ...[
                  Text("Bank: ${pay['bank_name'] ?? '-'}"),
                  Text("Account: ${pay['account'] ?? '-'}"),
                  Text("Reference: ${pay['transaction_ref'] ?? '-'}"),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
