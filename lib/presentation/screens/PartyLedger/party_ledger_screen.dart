import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_confirm_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_secret_password_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/core/utils/whatsapp_helper.dart';

import '../../widgets/components/app_textfield.dart';

class PartyLedgerScreen extends StatefulWidget {
  const PartyLedgerScreen({super.key});

  @override
  State<PartyLedgerScreen> createState() => _PartyLedgerScreenState();
}

class _PartyLedgerScreenState extends State<PartyLedgerScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  Map<String, dynamic>? party;

  bool loading = true;
  int? _expandedProductId;

  double totalBusiness = 0;
  double totalCash = 0;
  double balance = 0;
  double totalReturns = 0;
  double availableAdvance = 0;

  int totalCustomers = 0;
  int totalSuppliers = 0;
  late final isCustomer = party!['type'] == 'customer';
  String _userRole = 'SUPER_ADMIN';

  List<Map<String, dynamic>> cashRows = [];
  List<Map<String, dynamic>> productRows = [];
  final Set<int> _expandedInvoiceIds = {};
  final Map<int, List<Map<String, dynamic>>> _batchCache = {};

  /// 🔥 NEW: stock summary per product
  List<Map<String, dynamic>> productStockSummary = [];

  String formatDateTime(String isoString) {
    final dateTime = DateTime.parse(isoString);

    final date = DateFormat('dd MMM yyyy').format(dateTime);
    final time = DateFormat('hh:mm a').format(dateTime);

    return '$date  |  $time';
  }

  Future<void> _deleteAllCashEntries() async {
    final loc = AppLocalizations.of(context);
    final confirm = await AppConfirmDialog.danger(
      context,
      title: loc?.deleteAllCashTitle ?? 'Delete ALL Cash Entries',
      message:
          loc?.deleteAllCashMsg ??
          'This will permanently delete ALL cash entries.\n\nThis action CANNOT be undone.\n\nAre you sure?',
    );

    if (!confirm) return;

    await PartyDao.deleteAllCashForParty(party!['id']);

    loading = true;
    await _load();
  }

  Future<void> _deleteSingleCashEntry(int cashEntryId) async {
    final loc = AppLocalizations.of(context);
    final confirm = await AppConfirmDialog.danger(
      context,
      title: loc?.deleteCashTitle ?? 'Delete Cash Entry',
      message:
          loc?.deleteCashMsg ??
          'This will delete this entry.\nThis action cannot be undone.',
    );

    if (!confirm) return;

    await PartyDao.deleteCashEntryById(cashEntryId);

    loading = true;
    await _load();
  }

  Future<void> _showEditPartyDialog() async {
    final loc = AppLocalizations.of(context);
    final formKey = GlobalKey<FormState>();

    final nameCtrl = TextEditingController(text: party!['name']);
    final phoneCtrl = TextEditingController(text: party!['phone'] ?? '');
    final addressCtrl = TextEditingController(text: party!['address'] ?? '');

    final double currentOpeningBalance = await PartyDao.getOpeningBalance(
      party!['id'],
    );
    final openingBalanceCtrl = TextEditingController(
      text: currentOpeningBalance > 0
          ? CurrencyFormatter.formatRaw(currentOpeningBalance)
          : '',
    );

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          party!['type'] == 'customer'
              ? (loc?.editCustomer ?? 'Edit Customer')
              : (loc?.editSupplier ?? 'Edit Supplier'),
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: loc?.name ?? 'Name'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return loc?.nameRequired ?? 'Name is required';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: phoneCtrl,
                  decoration: InputDecoration(
                    labelText: loc?.phoneOptional ?? 'Phone (optional)',
                    hintText: loc?.phoneHint ?? 'e.g. 03000000000',
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return null;
                    }

                    final value = v.trim();
                    final phoneRegex = RegExp(r'^\+?\d{10,15}$');

                    if (!phoneRegex.hasMatch(value)) {
                      return loc?.validPhone ?? 'Enter a valid phone number';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: addressCtrl,
                  decoration: InputDecoration(
                    labelText: loc?.addressOptional ?? 'Address (optional)',
                  ),
                  maxLines: 2,
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: openingBalanceCtrl,
                  decoration: InputDecoration(
                    labelText:
                        loc?.openingBalanceOptional ??
                        'Opening Balance (optional)',
                    hintText: '5000',
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    if (v != null && v.trim().isNotEmpty) {
                      if (double.tryParse(v.replaceAll(',', '').trim()) ==
                          null) {
                        return loc?.enterValidNumber ?? 'Enter a valid number';
                      }
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            child: Text(loc?.save ?? 'Save'),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              await PartyDao.updateParty(
                partyId: party!['id'],
                name: nameCtrl.text.trim(),
                contact: phoneCtrl.text.trim().isEmpty
                    ? null
                    : phoneCtrl.text.trim(),
                address: addressCtrl.text.trim().isEmpty
                    ? null
                    : addressCtrl.text.trim(),
              );

              final double newOpeningBalance = double.tryParse(
                    openingBalanceCtrl.text.replaceAll(',', '').trim(),
                  ) ??
                  0;
              await PartyDao.updateOpeningBalance(
                partyId: party!['id'],
                businessId: party!['business_id'],
                type: party!['type'],
                newBalance: newOpeningBalance,
              );

              final freshParty = await PartyDao.getById(party!['id']);
              if (freshParty != null) {
                party = freshParty;
              }

              if (!mounted) return;
              Navigator.pop(context);

              loading = true;
              _batchCache.clear();
              await _load();
            },
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
    openingBalanceCtrl.dispose();
  }

  Future<void> _showWhatsAppDialog() async {
    if (party == null) return;

    final phoneCtrl = TextEditingController(
      text: party!['phone']?.toString() ?? '',
    );
    final msgCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) {
        final loc = AppLocalizations.of(ctx);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.chat,
                  color: Color(0xFF25D366),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  loc?.shareOnWhatsApp ?? 'Share on WhatsApp',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Party Details Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              party!['name'] ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isCustomer
                                    ? (loc?.customer ?? 'Customer')
                                    : (loc?.supplier ?? 'Supplier'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isCustomer
                                  ? (loc?.totalSalesColon ?? 'Total Sales:')
                                  : (loc?.totalPurchasesColon ??
                                        'Total Purchases:'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            Text(
                              'Rs ${CurrencyFormatter.format(totalBusiness)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isCustomer
                                  ? (loc?.totalReceivedColon ??
                                        'Total Received:')
                                  : (loc?.totalPaidColon ?? 'Total Paid:'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            Text(
                              'Rs ${CurrencyFormatter.format(totalCash)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isCustomer
                                    ? Colors.green.shade800
                                    : Colors.red.shade800,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              balance.abs() < 0.001
                                  ? (loc?.balanceColon ?? 'Balance:')
                                  : (isCustomer
                                        ? (balance > 0
                                              ? (loc?.receivable ??
                                                    'Receivable')
                                              : (loc?.payableOrAdvance ??
                                                    'Payable / Advance:'))
                                        : (balance > 0
                                              ? (loc?.payable ?? 'Payable')
                                              : (loc?.receivableOrAdvance ??
                                                    'Receivable / Advance:'))),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              balance.abs() < 0.001
                                  ? 'Rs 0.00'
                                  : (balance < 0
                                        ? '- Rs ${CurrencyFormatter.format(balance.abs())}'
                                        : 'Rs ${CurrencyFormatter.format(balance.abs())}'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: balance.abs() < 0.001
                                    ? Colors.grey
                                    : (isCustomer
                                          ? (balance > 0
                                                ? Colors.green.shade800
                                                : Colors.red.shade800)
                                          : (balance > 0
                                                ? Colors.red.shade800
                                                : Colors.green.shade800)),
                              ),
                            ),
                          ],
                        ),
                        if (availableAdvance > 0.01) ...[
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
                                  'Rs ${CurrencyFormatter.format(availableAdvance)}',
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
                  const SizedBox(height: 14),

                  // Phone Input
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText:
                          loc?.whatsAppPhoneNumber ?? 'WhatsApp / Phone Number',
                      hintText: loc?.phoneExampleHint ?? 'e.g. 03101234567',
                      prefixIcon: const Icon(
                        Icons.phone,
                        color: Color(0xFF25D366),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Custom Message Input
                  TextFormField(
                    controller: msgCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText:
                          loc?.customMessageOptional ??
                          'Custom Message / Note (Optional)',
                      hintText:
                          loc?.customMessageHint ??
                          'Write a custom note to include in the message (e.g. Please clear balance soon)...',
                      alignLabelWithHint: true,
                      prefixIcon: const Icon(
                        Icons.edit_note,
                        color: Colors.blueGrey,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.send, size: 18),
              label: Text(
                loc?.sendOnWhatsApp ?? 'Send on WhatsApp',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await WhatsAppHelper.sharePartyLedgerSummary(
                    party: party!,
                    isCustomer: isCustomer,
                    totalBusiness: totalBusiness,
                    totalCash: totalCash,
                    balance: balance,
                    customMessage: msgCtrl.text.trim().isEmpty
                        ? null
                        : msgCtrl.text.trim(),
                    targetPhone: phoneCtrl.text.trim().isEmpty
                        ? null
                        : phoneCtrl.text.trim(),
                  );
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${loc?.couldNotOpenWhatsApp ?? "Could not open WhatsApp"}: $e',
                        ),
                      ),
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteTransaction(int transactionId) async {
    final loc = AppLocalizations.of(context);
    final ok = await AppSecretPasswordDialog.confirm(context);
    if (!ok) return;

    if (!mounted) return;

    try {
      await TransactionService.deleteTransaction(transactionId);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc?.transactionDeleted ?? 'Transaction deleted successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );

      setState(() => loading = true);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    CloudSyncService().syncFinishedTrigger.addListener(_onSyncRefresh);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_onSyncRefresh);
    super.dispose();
  }

  Future<void> _onSyncRefresh() async {
    if (!mounted || party == null) return;
    final freshParty = await PartyDao.getById(party!['id']);
    if (freshParty != null && mounted) {
      party = freshParty;
      await _load();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (party != null) return;

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args == null) {
      loading = false;
      return;
    }

    final arg = args as Map<String, dynamic>;

    PartyDao.getById(arg['id']).then((freshParty) {
      if (!mounted || freshParty == null) return;

      party = freshParty;
      _load();
    });
  }

  Future<void> _load() async {
    _batchCache.clear();
    await CloudSyncService().rescueImportedPartyBalances();
    _userRole = await UserDao.getUserRole();
    final freshParty = await PartyDao.getById(party!['id']);
    if (freshParty != null) party = freshParty;
    final data = await PartyDao.ledgerDetailed(party!['id']);
    final summary = await PartyDao.partySummaryByItems(party!['id']);

    productStockSummary = await PartyDao.partyProductStockSummary(party!['id']);

    final businessId = party!['business_id'] as int;

    totalCustomers = await PartyDao.totalCustomers(businessId);
    totalSuppliers = await PartyDao.totalSuppliers(businessId);

    if (!mounted) return;
    setState(() {
      productRows = data['products']!;
      cashRows = data['cash']!;
      totalBusiness = summary['total']!;
      totalCash = summary['cash']!;
      balance = summary['balance']!;
      totalReturns = summary['returns'] ?? 0.0;
      availableAdvance = summary['extra_amount'] ?? 0.0;
      loading = false;
    });
  }

  Future<List<Map<String, dynamic>>> _loadBatches(
    int supplierId,
    int productId,
  ) async {
    if (_batchCache.containsKey(productId)) {
      return _batchCache[productId]!;
    }

    final rows = await PartyDao.supplierBatchStock(supplierId, productId);

    _batchCache[productId] = rows;
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final showSidebar = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      appBar: showSidebar
          ? null
          : AppBar(
              title: Text(
                party?['name'] ?? 'Ledger',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              elevation: 0,
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1152D4),
            ),
      drawer: showSidebar
          ? null
          : const Sidebar(activeRoute: AppRoutes.partyLedger),
      body: Row(
        children: [
          if (showSidebar) const Sidebar(activeRoute: AppRoutes.partyLedger),
          Expanded(
            child: Padding(
              padding: showSidebar
                  ? const EdgeInsets.all(24)
                  : const EdgeInsets.all(12),
              child: DefaultTabController(
                length: isCustomer ? 2 : 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _summaryHeader(isCustomer),
                    const SizedBox(height: 24),

                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: TabBar(
                        labelColor: Colors.black,
                        unselectedLabelColor: Colors.black54,
                        indicatorColor: Colors.blue,
                        tabs: [
                          Tab(text: loc?.cashEntries ?? 'Cash Entries'),
                          Tab(text: loc?.productEntries ?? 'Product Entries'),
                          if (!isCustomer)
                            Tab(text: loc?.stockSummary ?? 'Stock Summary'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    Expanded(
                      child: TabBarView(
                        children: [
                          _cashTable(),
                          _productEntriesTable(),
                          if (!isCustomer) _stockSummaryTable(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryHeader(bool isCustomer) {
    final loc = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        if (isMobile) {
          return AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            party!['name'],
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            isCustomer
                                ? (loc?.customer ?? 'Customer')
                                : (loc?.supplier ?? 'Supplier'),
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_userRole != 'SALESMAN')
                      IconButton(
                        tooltip: isCustomer
                            ? (loc?.editCustomer ?? 'Edit Customer')
                            : (loc?.editSupplier ?? 'Edit Supplier'),
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: _showEditPartyDialog,
                      ),
                    IconButton(
                      tooltip: loc?.shareOnWhatsApp ?? 'Share on WhatsApp',
                      icon: const Icon(
                        Icons.chat_outlined,
                        size: 20,
                        color: Color(0xFF25D366),
                      ),
                      onPressed: _showWhatsAppDialog,
                    ),
                    if (!isCustomer) ...[
                      IconButton(
                        tooltip:
                            loc?.supplierBatchReport ?? 'Supplier Batch Report',
                        icon: const Icon(
                          Icons.inventory_2_outlined,
                          size: 20,
                          color: Color(0xFF1152D4),
                        ),
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.supplierBatchReport,
                            arguments: party,
                          );
                        },
                      ),
                      IconButton(
                        tooltip: loc?.printStockReport ?? 'Print Stock Report',
                        icon: const Icon(
                          Icons.print,
                          size: 20,
                          color: Colors.blueGrey,
                        ),
                        onPressed: () async {
                          final stockData =
                              await PartyDao.getSupplierPurchasedStock(
                                party!['id'],
                              );
                          if (stockData.isEmpty && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  loc?.noPurchasedProductsFound ??
                                      'No purchased products found for this supplier.',
                                ),
                              ),
                            );
                            return;
                          }
                          if (context.mounted) {
                            await PdfService.generateSupplierStockPdf(
                              party: party!,
                              stockData: stockData,
                              context: context,
                              share: true,
                            );
                          }
                        },
                      ),
                    ],

                    IconButton(
                      tooltip: loc?.pdfStatement ?? 'Statement PDF',
                      icon: const Icon(
                        Icons.picture_as_pdf,
                        size: 20,
                        color: Color(0xFF1152D4),
                      ),
                      onPressed: () async {
                        await PdfService.generateFullStatementPdf(
                          party: party!,
                          context: context,
                        );
                      },
                    ),
                    IconButton(
                      tooltip: loc?.shareStatement ?? 'Share Statement',
                      icon: const Icon(
                        Icons.share,
                        size: 20,
                        color: Color(0xFF1152D4),
                      ),
                      onPressed: () async {
                        await PdfService.generateFullStatementPdf(
                          party: party!,
                          share: true,
                        );
                      },
                    ),
                    if (isCustomer || _userRole != 'SALESMAN') ...[
                      const SizedBox(width: 4),
                      ElevatedButton(
                        onPressed: _openSettlement,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          backgroundColor: isCustomer
                              ? Colors.green
                              : Colors.orange.shade800,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(isCustomer ? 'Receive' : 'Pay'),
                      ),
                    ],
                  ],
                ),
                const Divider(),
                Text(
                  'Contact: ${party!['phone'] ?? '-'}',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 12),
                _summaryItemLine(
                  isCustomer
                      ? (loc?.totalSales ?? 'Total Sales')
                      : (loc?.totalPurchases ?? 'Total Purchases'),
                  'Rs ${CurrencyFormatter.format(totalBusiness)}',
                ),
                if (totalReturns > 0.001)
                  _summaryItemLine(
                    loc?.returns ?? 'Returns',
                    'Rs ${CurrencyFormatter.format(totalReturns)}',
                  ),
                if (availableAdvance > 0.001)
                  _summaryItemLine(
                    loc?.advanceCredit ?? 'Extra Amount / Advance',
                    'Rs ${CurrencyFormatter.format(availableAdvance)}',
                  ),
                _summaryItemLine(
                  isCustomer
                      ? (loc?.totalReceived ?? 'Total Received')
                      : (loc?.totalPaid ?? 'Total Paid'),
                  'Rs ${CurrencyFormatter.format(totalCash)}',
                  valueColor: isCustomer
                      ? AppColors.success
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      balance.abs() < 0.001
                          ? (loc?.balance ?? 'Balance')
                          : (isCustomer
                                ? (balance > 0
                                      ? '${loc?.balance ?? "Balance"} (${loc?.toReceive ?? "To Receive"})'
                                      : '${loc?.balance ?? "Balance"} (${loc?.toPayAdvance ?? "To Pay / Adv"})')
                                : (balance > 0
                                      ? '${loc?.balance ?? "Balance"} (${loc?.toPay ?? "To Pay"})'
                                      : '${loc?.balance ?? "Balance"} (${loc?.toReceiveAdvance ?? "To Receive / Adv"})')),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      balance.abs() < 0.001
                          ? 'Rs 0.00'
                          : (balance < 0
                                ? '- Rs ${CurrencyFormatter.format(balance.abs())}'
                                : 'Rs ${CurrencyFormatter.format(balance.abs())}'),
                      style: TextStyle(
                        color: balance.abs() < 0.001
                            ? AppColors.textLight
                            : (isCustomer
                                  ? (balance > 0
                                        ? AppColors.success
                                        : Theme.of(context).colorScheme.error)
                                  : (balance > 0
                                        ? Theme.of(context).colorScheme.error
                                        : AppColors.success)),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        final bool isZero = balance.abs() < 0.001;
        final bool isReceivable = isCustomer
            ? balance > 0.001
            : balance < -0.001;
        final Color balanceColor = isZero
            ? AppColors.textLight
            : (isReceivable
                  ? AppColors.success
                  : Theme.of(context).colorScheme.error);
        final String balanceText = isZero
            ? '${loc?.balance ?? 'Balance'}: Rs 0.00'
            : (isCustomer
                  ? (balance > 0
                        ? '${loc?.balance ?? 'Balance'} (To Receive): Rs ${CurrencyFormatter.format(balance.abs())}'
                        : '${loc?.balance ?? 'Balance'} (To Pay / Adv): - Rs ${CurrencyFormatter.format(balance.abs())}')
                  : (balance > 0
                        ? '${loc?.balance ?? 'Balance'} (To Pay): Rs ${CurrencyFormatter.format(balance.abs())}'
                        : '${loc?.balance ?? 'Balance'} (To Receive / Adv): - Rs ${CurrencyFormatter.format(balance.abs())}'));

        return AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        party!['name'],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isCustomer ? 'Customer' : 'Supplier',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      Text(
                        'Contact: ${party!['phone'] ?? '-'}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Customers: $totalCustomers   |   Suppliers: $totalSuppliers',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: isCustomer
                            ? (loc?.editCustomer ?? 'Edit Customer')
                            : (loc?.editSupplier ?? 'Edit Supplier'),
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: _showEditPartyDialog,
                      ),
                      IconButton(
                        tooltip: loc?.shareOnWhatsApp ?? 'Share on WhatsApp',
                        icon: const Icon(
                          Icons.chat_outlined,
                          size: 20,
                          color: Color(0xFF25D366),
                        ),
                        onPressed: _showWhatsAppDialog,
                      ),
                      IconButton(
                        tooltip: loc?.pdfStatement ?? 'Statement PDF',
                        icon: const Icon(
                          Icons.picture_as_pdf,
                          size: 20,
                          color: Color(0xFF1152D4),
                        ),
                        onPressed: () async {
                          await PdfService.generateFullStatementPdf(
                            party: party!,
                            context: context,
                          );
                        },
                      ),
                      IconButton(
                        tooltip: loc?.shareStatement ?? 'Share Statement',
                        icon: const Icon(
                          Icons.share,
                          size: 20,
                          color: Color(0xFF1152D4),
                        ),
                        onPressed: () async {
                          await PdfService.generateFullStatementPdf(
                            party: party!,
                            share: true,
                          );
                        },
                      ),
                      if (!isCustomer) ...[
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.inventory_2_outlined,
                            size: 16,
                          ),
                          label: Text(loc?.batchReport ?? 'Batch Report'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1152D4),
                            side: const BorderSide(color: Color(0xFF1152D4)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              AppRoutes.supplierBatchReport,
                              arguments: party,
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip:
                              loc?.printStockReport ?? 'Print Stock Report',
                          icon: const Icon(
                            Icons.print,
                            size: 20,
                            color: Colors.blueGrey,
                          ),
                          onPressed: () async {
                            final stockData =
                                await PartyDao.getSupplierPurchasedStock(
                                  party!['id'],
                                );
                            if (stockData.isEmpty && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    loc?.noPurchasedProductsFound ??
                                        'No purchased products found for this supplier.',
                                  ),
                                ),
                              );
                              return;
                            }
                            if (context.mounted) {
                              await PdfService.generateSupplierStockPdf(
                                party: party!,
                                stockData: stockData,
                                context: context,
                                share: true,
                              );
                            }
                          },
                        ),
                      ],
                      if (isCustomer || _userRole != 'SALESMAN') ...[
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _openSettlement,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            backgroundColor: isCustomer
                                ? Colors.green
                                : Colors.orange.shade800,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(isCustomer ? 'Receive' : 'Pay'),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    isCustomer
                        ? '${loc?.totalSales ?? 'Total Sales'}: Rs ${CurrencyFormatter.format(totalBusiness)}'
                        : '${loc?.totalPurchases ?? 'Total Purchases'}: Rs ${CurrencyFormatter.format(totalBusiness)}',
                  ),
                  if (totalReturns > 0.001)
                    Text(
                      '${loc?.returns ?? 'Returns'}: Rs ${CurrencyFormatter.format(totalReturns)}',
                      style: const TextStyle(
                        color: Colors.deepOrange,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  if (availableAdvance > 0.001)
                    Text(
                      '${loc?.advanceCredit ?? 'Extra Amount / Advance'}: Rs ${CurrencyFormatter.format(availableAdvance)}',
                      style: const TextStyle(
                        color: Color(0xFF059669),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  Text(
                    isCustomer
                        ? '${loc?.received ?? 'Received'}: Rs ${CurrencyFormatter.format(totalCash)}'
                        : '${loc?.paid ?? 'Paid'}: Rs ${CurrencyFormatter.format(totalCash)}',
                    style: TextStyle(
                      color: isCustomer
                          ? AppColors.success
                          : Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    balanceText,
                    style: TextStyle(
                      color: balanceColor,
                      fontSize: 18,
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

  void _openSettlement() async {
    if (party == null) return;
    final loc = AppLocalizations.of(context);
    final partyId = (party!['id'] as num).toInt();
    final summary = await PartyDao.partySummaryByItems(partyId);
    final double pending = (summary['balance'] as num?)?.toDouble() ?? balance;
    final double availableAdv =
        (summary['extra_amount'] as num?)?.toDouble() ?? availableAdvance;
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

    String paymentType = 'cash';
    DateTime date = DateTime.now();

    List<Map<String, dynamic>> pendingBills = await PartyDao.getPendingBills(
      partyId,
    );
    String? selectedBillNo;
    double selectedBillPending = 0;
    bool isSaving = false;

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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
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
                    color: (pending.abs() < 0.001
                        ? Colors.grey.shade100
                        : (pending > 0
                              ? (isCustomer
                                    ? Colors.green.shade50
                                    : Colors.orange.shade50)
                              : Colors.blue.shade50)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (pending.abs() < 0.001
                          ? Colors.grey.shade300
                          : (pending > 0
                                ? (isCustomer
                                      ? Colors.green.shade300
                                      : Colors.orange.shade300)
                                : Colors.blue.shade300)),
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
                              party!['name'] ?? '',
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
                      if (availableAdvance > 0.01) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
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
                                'Rs ${CurrencyFormatter.format(availableAdvance)}',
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
                  isSelected: availableAdv > 0.01
                      ? [
                          paymentType == 'cash',
                          paymentType == 'bank',
                          paymentType == 'advance',
                        ]
                      : [paymentType == 'cash', paymentType == 'bank'],
                  onPressed: (i) => setM(() {
                    if (availableAdv > 0.01) {
                      paymentType = i == 0
                          ? 'cash'
                          : (i == 1 ? 'bank' : 'advance');
                      if (paymentType == 'advance') {
                        final maxNeeded = selectedBillPending > 0
                            ? selectedBillPending
                            : (pending > 0 ? pending : availableAdv);
                        final toFill = availableAdv >= maxNeeded
                            ? maxNeeded
                            : availableAdv;
                        amountCtrl.text = toFill.toStringAsFixed(2);
                      }
                    } else {
                      paymentType = i == 0 ? 'cash' : 'bank';
                    }
                  }),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Text(loc?.cash ?? 'Cash'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Text(loc?.bank ?? 'Bank'),
                    ),
                    if (availableAdv > 0.01)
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
                if (paymentType == 'bank') ...[
                  if (bankAccounts.isNotEmpty) ...[
                    DropdownButtonFormField<int?>(
                      value: selectedBankAccountId,
                      decoration: InputDecoration(
                        labelText:
                            loc?.selectBankAccount ?? 'Select Bank Account',
                        prefixIcon: const Icon(Icons.account_balance, size: 20),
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
                          final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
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
                        hintText: loc?.bankNameHint ?? 'e.g. Meezan Bank, HBL',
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
                          loc?.referenceNoHint ?? 'e.g. Cheque # or Online Ref',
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              loc?.amountMustBeGreaterThanZero ??
                                  'Amount must be greater than zero',
                            ),
                          ),
                        );
                        return;
                      }

                      if (paymentType == 'advance' &&
                          amt > availableAdv + 0.01) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Amount cannot exceed available advance (Rs ${CurrencyFormatter.format(availableAdv)})',
                            ),
                          ),
                        );
                        return;
                      }

                      /// BANK VALIDATION
                      if (paymentType == 'bank' &&
                          bankCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              loc?.bankNameRequired ?? 'Bank name is required',
                            ),
                          ),
                        );
                        return;
                      }

                      setM(() => isSaving = true);

                      try {
                        await PartyDao.settleAmount(
                          partyId: partyId,
                          amount: amt,
                          isCustomer: isCustomer,
                          paymentType: paymentType,
                          paymentDate: date,
                          bankName: bankCtrl.text.trim(),
                          account: accCtrl.text.trim(),
                          ref: refCtrl.text.trim(),
                          billNo: selectedBillNo,
                          bankAccountId: paymentType == 'bank'
                              ? selectedBankAccountId
                              : null,
                          note: noteCtrl.text.trim().isNotEmpty
                              ? noteCtrl.text.trim()
                              : null,
                        );

                        if (!context.mounted) return;

                        Navigator.pop(context);
                        _load();
                      } catch (e) {
                        setM(() => isSaving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${loc?.errorSavingPayment ?? "Error saving payment"}: $e',
                              ),
                            ),
                          );
                        }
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
        ),
      ),
    );
  }

  Widget _summaryItemLine(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: valueColor,
              fontWeight: valueColor != null ? FontWeight.w600 : null,
            ),
          ),
        ],
      ),
    );
  }

  void _showLumpSumBreakdownDialog(Map<String, dynamic> r) {
    final double totalAmount = (r['cash_amount'] as num?)?.toDouble() ?? 0.0;
    final bool isIn = (r['cash_type']?.toString() ?? '') == 'in';
    final String paymentType = (r['payment_type']?.toString() ?? 'cash')
        .toUpperCase();
    final String paymentDate =
        (r['payment_date'] ?? r['created_at'])?.toString().split('T').first ??
        '';
    final List settlementItems = (r['settlement_items'] as List?) ?? [];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.blue,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  loc?.lumpSumSettlement ?? 'Lump Sum Settlement',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Total summary box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color:
                          (isIn
                                  ? AppColors.success
                                  : Theme.of(context).colorScheme.error)
                              .withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            (isIn
                                    ? AppColors.success
                                    : Theme.of(context).colorScheme.error)
                                .withOpacity(0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isIn
                                  ? (loc?.totalReceived ?? 'Total Received')
                                  : (loc?.totalPaid ?? 'Total Paid'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                paymentType,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rs ${CurrencyFormatter.format(totalAmount)}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: isIn
                                ? AppColors.success
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${loc?.date ?? "Date"}: $paymentDate  |  ${loc?.party ?? "Party"}: ${party?['name'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        if (r['note'] != null &&
                            r['note'].toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${loc?.note ?? "Note"}: ${r['note']}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Text(
                    '${loc?.billsPaidAgainstPayment ?? "Bills Paid Against This Payment"} (${settlementItems.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (settlementItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        loc?.noIndividualBillBreakdown ??
                            'No individual bill breakdown available.',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...settlementItems.map((item) {
                      final itemMap = item as Map<String, dynamic>;
                      final billNo = itemMap['bill_no']?.toString() ?? '-';
                      final paidAmt =
                          (itemMap['paid_amount'] as num?)?.toDouble() ?? 0.0;
                      final billTotal =
                          (itemMap['bill_total'] as num?)?.toDouble() ?? 0.0;
                      final billDate =
                          itemMap['bill_date']?.toString().split('T').first ??
                          '';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      billNo.startsWith('Bill') ||
                                              billNo.startsWith('Invoice') ||
                                              billNo.startsWith('Advance')
                                          ? billNo
                                          : '${loc?.bill ?? "Bill"} #$billNo',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (billTotal > 0) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        '(${loc?.total ?? "Total"}: Rs ${CurrencyFormatter.format(billTotal)})',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (billDate.isNotEmpty)
                                  Text(
                                    '${loc?.date ?? "Date"}: $billDate',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  loc?.paidAmount ?? 'Paid Amount',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  'Rs ${CurrencyFormatter.format(paidAmt)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(loc?.close ?? 'Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _cashTable() {
    final loc = AppLocalizations.of(context);
    if (cashRows.isEmpty) {
      return Center(child: Text(loc?.noCashEntries ?? 'No cash entries'));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return ListView.builder(
            itemCount: cashRows.length,
            itemBuilder: (context, i) {
              final r = cashRows[i];
              final double amount = (r['cash_amount'] as num?)?.toDouble() ?? 0;
              final bool isIn = (r['cash_type']?.toString() ?? '') == 'in';
              final String paymentType =
                  (r['payment_type']?.toString() ?? 'cash');
              final bool isSettlement =
                  ((r['total'] as num?)?.toDouble() ?? 0) == 0;
              final bool isLumpSum = r['is_lump_sum'] == true;

              return AppCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: isLumpSum
                      ? () => _showLumpSumBreakdownDialog(r)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(
                                  paymentType.toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (isLumpSum) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      loc?.lumpSum ?? 'Lump Sum',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.blue,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              'Rs ${CurrencyFormatter.format(amount)}',
                              style: TextStyle(
                                color: isIn ? Colors.green : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${loc?.bill ?? 'Bill'}: ${r['bill_no'] ?? '-'}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            Text(
                              '${loc?.date ?? 'Date'}: ${(r['payment_date'] ?? r['created_at'])?.toString().split('T').first ?? ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        if (r['note'] != null &&
                            r['note'].toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${loc?.note ?? "Note"}: ${r['note']}',
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: Colors.blueGrey.shade700,
                            ),
                          ),
                        ],
                        if (isLumpSum) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 14,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${loc?.tapToViewBreakdown ?? "Tap to view"} ${(r['settlement_items'] as List?)?.length ?? 1} ${loc?.settledBillsBreakdown ?? "settled bills breakdown"}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.blue,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              tooltip: 'Print Payment Slip',
                              icon: const Icon(
                                Icons.print_rounded,
                                color: Color(0xFF1152D4),
                                size: 20,
                              ),
                              onPressed: () {
                                PdfService.generatePaymentPdf(
                                  party: party!,
                                  payment: r,
                                  context: context,
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Share Payment Slip',
                              icon: const Icon(
                                Icons.share_outlined,
                                color: Color(0xFF1152D4),
                                size: 20,
                              ),
                              onPressed: () {
                                PdfService.generatePaymentPdf(
                                  party: party!,
                                  payment: r,
                                  share: true,
                                );
                              },
                            ),
                            if ((isSettlement || isLumpSum) &&
                                (r['id'] as int? ?? 0) != 0 &&
                                _userRole != 'SALESMAN')
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final ok =
                                      await AppSecretPasswordDialog.confirm(
                                        context,
                                      );
                                  if (!ok) return;
                                  await _deleteSingleCashEntry(r['id'] as int);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        }

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_userRole != 'SALESMAN')
                TextButton.icon(
                  icon: const Icon(Icons.delete_forever, color: Colors.red),
                  label: Text(
                    loc?.deleteAllCashEntries ?? 'Delete All Cash Entries',
                    style: const TextStyle(color: Colors.red),
                  ),
                  onPressed: _deleteAllCashEntries,
                ),

              const SizedBox(height: 8),
              _ledgerTableContainer(
                context,
                child: AppPaginatedTable<Map<String, dynamic>>(
                  columnSpacing: 24,
                  items: cashRows,
                  columns: [
                    DataColumn(label: Text(loc?.date ?? 'DATE')),
                    DataColumn(label: Text(loc?.mode ?? 'MODE')),
                    DataColumn(label: Text(loc?.bill ?? 'BILL')),
                    DataColumn(label: Text(loc?.detail ?? 'DETAIL')),
                    DataColumn(label: Text(loc?.amount ?? 'AMOUNT')),
                    DataColumn(label: Text(loc?.actionUpper ?? 'ACTION')),
                  ],
                  buildRow: (r) {
                    final int transactionId = (r['id'] as int?) ?? 0;
                    final double amount =
                        (r['cash_amount'] as num?)?.toDouble() ?? 0;
                    final bool isIn =
                        (r['cash_type']?.toString() ?? '') == 'in';
                    final String paymentType =
                        (r['payment_type']?.toString() ?? 'cash');
                    final bool isSettlement =
                        ((r['total'] as num?)?.toDouble() ?? 0) == 0;
                    final bool isLumpSum = r['is_lump_sum'] == true;

                    Widget billWidget;
                    if (isLumpSum) {
                      billWidget = InkWell(
                        onTap: () => _showLumpSumBreakdownDialog(r),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.blue.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.receipt_long_rounded,
                                size: 14,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                (r['bill_no'] ?? (loc?.lumpSum ?? 'Lump Sum'))
                                    .toString(),
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    } else {
                      billWidget = Text((r['bill_no'] ?? '-').toString());
                    }

                    String detail;
                    final noteStr = (r['note']?.toString() ?? '').trim();
                    final int settledCount =
                        (r['settlement_items'] as List?)?.length ?? 1;
                    if (isLumpSum) {
                      final String modeDesc = paymentType == 'cash'
                          ? (loc?.cash ?? 'Cash')
                          : '${loc?.bank ?? "Bank"}: ${r['bank_name'] ?? '-'}';
                      final String base = settledCount <= 1
                          ? modeDesc
                          : '$modeDesc • Settled $settledCount ${loc?.bills ?? "Bills"}';
                      detail = noteStr.isNotEmpty
                          ? '$base | ${loc?.note ?? "Note"}: $noteStr'
                          : base;
                    } else if (paymentType == 'cash') {
                      detail = noteStr.isNotEmpty
                          ? '${loc?.cash ?? "Cash"} | ${loc?.note ?? "Note"}: $noteStr'
                          : (loc?.cash ?? 'Cash');
                    } else {
                      final parts = <String>[];
                      if (r['bank_name'] != null) {
                        parts.add(r['bank_name'].toString());
                      }
                      if (r['account'] != null) {
                        parts.add(
                          '${loc?.accountNo ?? "Acc"}: ${r['account']}',
                        );
                      }
                      if (r['transaction_ref'] != null) {
                        parts.add(
                          '${loc?.reference ?? "Ref"}: ${r['transaction_ref']}',
                        );
                      }
                      if (noteStr.isNotEmpty) {
                        parts.add('${loc?.note ?? "Note"}: $noteStr');
                      }
                      detail = parts.isEmpty
                          ? (loc?.bank ?? 'Bank')
                          : parts.join(' | ');
                    }

                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            (r['payment_date'] ?? r['created_at'])
                                    ?.toString()
                                    .split('T')
                                    .first ??
                                '',
                          ),
                        ),
                        DataCell(Text(paymentType.toUpperCase())),
                        DataCell(billWidget),
                        DataCell(Text(detail)),
                        DataCell(
                          Text(
                            'Rs ${CurrencyFormatter.format(amount)}',
                            style: TextStyle(
                              color: isIn ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.print_rounded,
                                  color: Color(0xFF1152D4),
                                  size: 20,
                                ),
                                tooltip: 'Print Payment Slip',
                                onPressed: () {
                                  PdfService.generatePaymentPdf(
                                    party: party!,
                                    payment: r,
                                    context: context,
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.share_outlined,
                                  color: Color(0xFF1152D4),
                                  size: 19,
                                ),
                                tooltip: 'Share Payment Slip',
                                onPressed: () {
                                  PdfService.generatePaymentPdf(
                                    party: party!,
                                    payment: r,
                                    share: true,
                                  );
                                },
                              ),
                              if ((isSettlement || isLumpSum) &&
                                  transactionId != 0 &&
                                  _userRole != 'SALESMAN')
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  tooltip: loc?.deleteEntry ?? 'Delete entry',
                                  onPressed: () async {
                                    final ok =
                                        await AppSecretPasswordDialog.confirm(
                                          context,
                                        );
                                    if (!ok) return;
                                    await _deleteSingleCashEntry(transactionId);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stockSummaryTable() {
    if (isCustomer) {
      return Center(
        child: Text(
          loc?.stockSummaryOnlyForSuppliers ??
              'Stock summary is only available for suppliers.',
        ),
      );
    }

    if (productStockSummary.isEmpty) {
      return Center(child: Text(loc?.noProductData ?? 'No product data'));
    }

    return ListView.builder(
      itemCount: productStockSummary.length,
      itemBuilder: (context, index) {
        final r = productStockSummary[index];

        final productId = r['product_id'] as int;
        final purchased = (r['total_purchased'] as num?)?.toDouble() ?? 0;
        final sold = (r['total_sold'] as num?)?.toDouble() ?? 0;
        final remaining = (r['remaining_stock'] as num?)?.toDouble() ?? 0;

        return AppCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            initiallyExpanded: _expandedProductId == productId,
            onExpansionChanged: (expanded) {
              setState(() {
                _expandedProductId = expanded ? productId : null;
              });
            },
            title: Text(
              r['product_name'],
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Wrap(
              spacing: 8,
              children: [
                _qtyChip(
                  loc?.purchased ?? 'Purchased',
                  purchased,
                  AppColors.primary,
                ),
                _qtyChip(
                  loc?.sold ?? 'Sold',
                  sold,
                  Theme.of(context).colorScheme.error,
                ),
                _qtyChip(
                  loc?.remaining ?? 'Remaining',
                  remaining,
                  AppColors.success,
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _loadBatches(party!['id'], productId),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }

                    final batches = snapshot.data!;
                    if (batches.isEmpty) {
                      return Text(loc?.noBatchData ?? 'No batch data');
                    }

                    return Column(
                      children: batches.map((b) {
                        final int batchId = b['id'] as int;
                        final int transactionId =
                            b['source_transaction_id'] as int;
                        final double purchased =
                            (b['purchased'] as num?)?.toDouble() ?? 0;
                        final double sold =
                            (b['sold'] as num?)?.toDouble() ?? 0;
                        final double remaining =
                            (b['remaining'] as num?)?.toDouble() ?? 0;
                        final double rate =
                            (b['purchase_rate'] as num?)?.toDouble() ?? 0;

                        String formatRate(double rate) {
                          return rate % 1 == 0
                              ? rate.toInt().toString()
                              : rate.toStringAsFixed(4);
                        }

                        return AppCard(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${loc?.container ?? "Container"}: ${b['container_no'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    formatDateTime(b['received_at'] as String),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.blueGrey,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${loc?.qty ?? "Qty"}: $purchased | ${loc?.sold ?? "Sold"}: $sold | ${loc?.remaining ?? "Rem"}: $remaining',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${loc?.rate ?? "Rate"}: Rs ${CurrencyFormatter.format(rate)} | ${loc?.billTotal ?? "Bill Total"}: Rs ${CurrencyFormatter.format(b['bill_total'] ?? (purchased * rate))}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              if ((b['labour_charge'] ?? 0) > 0 ||
                                  (b['transport_charge'] ?? 0) > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    '${loc?.labour ?? "Labour"}: Rs ${CurrencyFormatter.format(b['labour_charge'] ?? 0)} | ${loc?.transport ?? "Transport"}: Rs ${CurrencyFormatter.format(b['transport_charge'] ?? 0)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.blueGrey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),

                              const Divider(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    icon: const Icon(
                                      Icons.analytics_outlined,
                                      color: Colors.blue,
                                      size: 18,
                                    ),
                                    label: Text(loc?.audit ?? 'Audit'),
                                    onPressed: () {
                                      Navigator.pushNamed(
                                        context,
                                        AppRoutes.batchAudit,
                                        arguments: batchId,
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  if (_userRole != 'SALESMAN') ...[
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      icon: const Icon(Icons.edit, size: 18),
                                      label: Text(
                                        loc?.editInvoice ?? 'Edit Invoice',
                                      ),
                                      onPressed: () async {
                                        await Navigator.pushNamed(
                                          context,
                                          AppRoutes.transactionEdit,
                                          arguments: transactionId,
                                        );
                                        setState(() => loading = true);
                                        await _load();
                                      },
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _qtyChip(String label, double value, Color color) {
    return Chip(
      label: Text(
        '${label.substring(0, 1)}: ${value.toStringAsFixed(1)}',
        style: const TextStyle(fontSize: 10),
      ),
      backgroundColor: color.withValues(alpha: 0.1),
      labelStyle: TextStyle(color: color),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }

  List<Map<String, dynamic>> _groupProductRowsByInvoice() {
    final Map<int, Map<String, dynamic>> grouped = {};
    final List<Map<String, dynamic>> ordered = [];

    for (final r in productRows) {
      final int txId = (r['transaction_id'] as num).toInt();
      final double qty = (r['quantity'] as num?)?.toDouble() ?? 0.0;
      final double price = (r['price'] as num?)?.toDouble() ?? 0.0;
      final double lineTotal = qty * price;

      if (!grouped.containsKey(txId)) {
        final double billTotal =
            (r['bill_total'] as num?)?.toDouble() ?? lineTotal;
        final double paidAmt = (r['paid_amount'] as num?)?.toDouble() ?? 0.0;
        final inv = <String, dynamic>{
          'id': txId,
          'transaction_id': txId,
          'bill_no': r['bill_no'],
          'type': r['type'],
          'is_return': r['is_return'],
          'salesman': r['salesman'],
          'vehicle_no': r['vehicle_no'],
          'customer_details': r['customer_details'],
          'sale_mode': r['sale_mode'],
          'sale_status': r['sale_status'],
          'created_at': r['display_date'] ?? r['created_at'],
          'display_date': r['display_date'] ?? r['created_at'],
          'total': billTotal,
          'bill_total': billTotal,
          'discount': (r['bill_discount'] as num?)?.toDouble() ?? 0.0,
          'discount_percent':
              (r['bill_discount_percent'] as num?)?.toDouble() ?? 0.0,
          'paid_amount': paidAmt,
          'received': paidAmt,
          'labour_charge': (r['labour_charge'] as num?)?.toDouble() ?? 0.0,
          'transport_charge':
              (r['transport_charge'] as num?)?.toDouble() ?? 0.0,
          'items_subtotal': lineTotal,
          'total_qty': qty,
          'items': <Map<String, dynamic>>[Map<String, dynamic>.from(r)],
        };
        grouped[txId] = inv;
        ordered.add(inv);
      } else {
        final inv = grouped[txId]!;
        inv['items_subtotal'] =
            ((inv['items_subtotal'] as num).toDouble()) + lineTotal;
        inv['total_qty'] = ((inv['total_qty'] as num).toDouble()) + qty;
        (inv['items'] as List<Map<String, dynamic>>).add(
          Map<String, dynamic>.from(r),
        );
      }
    }

    return ordered;
  }

  String _formatCleanQty(double val) {
    if ((val - val.roundToDouble()).abs() < 0.001) {
      return val.round().toString();
    }
    return val
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  String _extractItemMeta(Map<String, dynamic> item) {
    final List<String> parts = [];
    final String container = item['container_no']?.toString().trim() ?? '';
    final String serial = item['serial_no']?.toString().trim() ?? '';
    if (container.isNotEmpty) parts.add('Container: $container');
    if (serial.isNotEmpty) parts.add('Serial/IMEI: $serial');
    final rawCustom = item['custom_attributes'];
    if (rawCustom != null && rawCustom.toString().trim().isNotEmpty) {
      try {
        final decoded = rawCustom is String ? jsonDecode(rawCustom) : rawCustom;
        if (decoded is Map && decoded.isNotEmpty) {
          for (final entry in decoded.entries) {
            final v = entry.value?.toString().trim() ?? '';
            if (v.isNotEmpty) {
              parts.add('${entry.key}: $v');
            }
          }
        }
      } catch (_) {}
    }
    return parts.join('  •  ');
  }

  Widget _buildExpandedInvoiceItemsPanel(
    Map<String, dynamic> inv,
    bool isMobile,
  ) {
    final items = List<Map<String, dynamic>>.from(inv['items'] as List);
    final double subtotal = (inv['items_subtotal'] as num?)?.toDouble() ?? 0.0;
    final double billTotal = (inv['total'] as num?)?.toDouble() ?? subtotal;
    final double discount = (inv['discount'] as num?)?.toDouble() ?? 0.0;
    final double labour = (inv['labour_charge'] as num?)?.toDouble() ?? 0.0;
    final double transport =
        (inv['transport_charge'] as num?)?.toDouble() ?? 0.0;
    final double paid = (inv['paid_amount'] as num?)?.toDouble() ?? 0.0;
    final bool isReturn =
        (inv['is_return'] as num?)?.toInt() == 1 ||
        (inv['bill_no']?.toString().startsWith('RET-') ?? false);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
      ),
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 16,
                    color: Color(0xFF1152D4),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Products in Bill #${inv['bill_no'] ?? inv['id']} (${items.length} ${items.length == 1 ? "Item" : "Items"})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF1152D4),
                    ),
                  ),
                ],
              ),
              if ((inv['salesman']?.toString().trim().isNotEmpty ?? false) ||
                  (inv['vehicle_no']?.toString().trim().isNotEmpty ?? false))
                Text(
                  [
                    if (inv['salesman']?.toString().trim().isNotEmpty ?? false)
                      'Salesman: ${inv['salesman']}',
                    if (inv['vehicle_no']?.toString().trim().isNotEmpty ??
                        false)
                      'Vehicle: ${inv['vehicle_no']}',
                  ].join('  |  '),
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (isMobile)
            ...items.asMap().entries.map((entry) {
              final idx = entry.key + 1;
              final it = entry.value;
              final double qty = (it['quantity'] as num?)?.toDouble() ?? 0.0;
              final double bQty =
                  (it['base_quantity'] as num?)?.toDouble() ?? qty;
              final double price = (it['price'] as num?)?.toDouble() ?? 0.0;
              final double lineTotal = qty * price;
              final String sUnit =
                  (it['sale_unit']?.toString().trim().isNotEmpty ?? false)
                  ? it['sale_unit'].toString().trim()
                  : (it['product_unit']?.toString().trim() ?? '');
              final String bUnit =
                  (it['base_unit']?.toString().trim().isNotEmpty ?? false)
                  ? it['base_unit'].toString().trim()
                  : (it['product_unit']?.toString().trim() ?? '');
              final bool hasConv =
                  (qty - bQty).abs() > 0.001 &&
                  bUnit.isNotEmpty &&
                  sUnit.toLowerCase() != bUnit.toLowerCase();
              final String qtyDisplay =
                  '${_formatCleanQty(qty)}${sUnit.isNotEmpty ? " $sUnit" : ""}${hasConv ? " (${_formatCleanQty(bQty)} $bUnit)" : ""}';
              final String meta = _extractItemMeta(it);

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '$idx. ${it['product_name'] ?? "Product"}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          'Rs ${CurrencyFormatter.format(lineTotal)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Qty: $qtyDisplay   ×   Rate: Rs ${CurrencyFormatter.format(price)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.blueGrey,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            })
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Table(
                columnWidths: const {
                  0: FixedColumnWidth(44),
                  1: FlexColumnWidth(3.4),
                  2: FlexColumnWidth(1.6),
                  3: FlexColumnWidth(1.5),
                  4: FlexColumnWidth(1.6),
                },
                border: TableBorder(
                  horizontalInside: BorderSide(color: Colors.grey.shade200),
                ),
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                    ),
                    children: const [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Text(
                          '#',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Text(
                          'PRODUCT DETAILS',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Text(
                          'QUANTITY',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Text(
                          'UNIT PRICE',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Text(
                          'ITEM TOTAL',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ...items.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final it = entry.value;
                    final double qty =
                        (it['quantity'] as num?)?.toDouble() ?? 0.0;
                    final double bQty =
                        (it['base_quantity'] as num?)?.toDouble() ?? qty;
                    final double price =
                        (it['price'] as num?)?.toDouble() ?? 0.0;
                    final double lineTotal = qty * price;
                    final String sUnit =
                        (it['sale_unit']?.toString().trim().isNotEmpty ?? false)
                        ? it['sale_unit'].toString().trim()
                        : (it['product_unit']?.toString().trim() ?? '');
                    final String bUnit =
                        (it['base_unit']?.toString().trim().isNotEmpty ?? false)
                        ? it['base_unit'].toString().trim()
                        : (it['product_unit']?.toString().trim() ?? '');
                    final bool hasConv =
                        (qty - bQty).abs() > 0.001 &&
                        bUnit.isNotEmpty &&
                        sUnit.toLowerCase() != bUnit.toLowerCase();
                    final String qtyDisplay =
                        '${_formatCleanQty(qty)}${sUnit.isNotEmpty ? " $sUnit" : ""}${hasConv ? " (${_formatCleanQty(bQty)} $bUnit)" : ""}';
                    final String meta = _extractItemMeta(it);

                    return TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          child: Text(
                            '$idx',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                it['product_name']?.toString() ?? 'Product',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              if (meta.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    meta,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.blueGrey,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          child: Text(
                            qtyDisplay,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          child: Text(
                            'Rs ${CurrencyFormatter.format(price)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          child: Text(
                            'Rs ${CurrencyFormatter.format(lineTotal)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 18,
            runSpacing: 6,
            children: [
              Text(
                'Items Subtotal: Rs ${CurrencyFormatter.format(subtotal)}',
                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
              ),
              if (discount > 0.009)
                Text(
                  'Discount: - Rs ${CurrencyFormatter.format(discount)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.deepOrange,
                  ),
                ),
              if (labour > 0.009)
                Text(
                  'Labour: Rs ${CurrencyFormatter.format(labour)}',
                  style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                ),
              if (transport > 0.009)
                Text(
                  'Transport: Rs ${CurrencyFormatter.format(transport)}',
                  style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                ),
              if (!isReturn && paid > 0.009)
                Text(
                  'Paid on Bill: Rs ${CurrencyFormatter.format(paid)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade700,
                  ),
                ),
              Text(
                '${isReturn ? "Return Total" : "Invoice Total"}: ${isReturn ? "- " : ""}Rs ${CurrencyFormatter.format(billTotal)}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isReturn ? Colors.deepOrange : const Color(0xFF1152D4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _productEntriesTable() {
    if (productRows.isEmpty) {
      return Center(child: Text(loc?.noProductData ?? 'No product data'));
    }

    final invoiceGroups = _groupProductRowsByInvoice();

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = constraints.maxWidth < 700;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isMobile)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 28),
                    SizedBox(
                      width: 115,
                      child: Text(
                        'TYPE',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'INVOICE / BILL #',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'DATE',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'PRODUCTS',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'BILL TOTAL',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: Text(
                        'ACTION',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: invoiceGroups.length,
                itemBuilder: (context, index) {
                  final inv = invoiceGroups[index];
                  final int txId = (inv['transaction_id'] as num).toInt();
                  final bool isExpanded = _expandedInvoiceIds.contains(txId);
                  final List<Map<String, dynamic>> invItems =
                      List<Map<String, dynamic>>.from(inv['items'] as List);
                  final double totalQty =
                      (inv['total_qty'] as num?)?.toDouble() ?? 0.0;
                  final double billTotal =
                      (inv['total'] as num?)?.toDouble() ?? 0.0;
                  final double labour =
                      (inv['labour_charge'] as num?)?.toDouble() ?? 0.0;
                  final double transport =
                      (inv['transport_charge'] as num?)?.toDouble() ?? 0.0;
                  final bool isReturn =
                      (inv['is_return'] as num?)?.toInt() == 1 ||
                      (inv['bill_no']?.toString().startsWith('RET-') ?? false);
                  final bool isSale = inv['type'] == 'sale';
                  final String billNoDisplay =
                      inv['bill_no']?.toString() ?? '$txId';
                  final String rawDate =
                      (inv['display_date'] ?? inv['created_at'] ?? '')
                          .toString();
                  String dateDisplay = rawDate.split('T').first;
                  try {
                    dateDisplay = DateFormat(
                      'dd MMM yyyy, hh:mm a',
                    ).format(DateTime.parse(rawDate).toLocal());
                  } catch (_) {}

                  final Color badgeColor = isReturn
                      ? Colors.deepOrange
                      : (isSale ? Colors.green : Colors.orange.shade800);
                  final String badgeLabel = isReturn
                      ? (isSale
                            ? (loc?.saleReturn ?? 'SALE RETURN')
                            : (loc?.purchaseReturn ?? 'PURCHASE RETURN'))
                      : (isSale
                            ? (loc?.saleCaps ?? 'SALE')
                            : (isCustomer
                                  ? (loc?.purchaseContra ?? 'PURCHASE (CONTRA)')
                                  : (loc?.purchaseCaps ?? 'PURCHASE')));

                  void toggleExpand() {
                    setState(() {
                      if (isExpanded) {
                        _expandedInvoiceIds.remove(txId);
                      } else {
                        _expandedInvoiceIds.add(txId);
                      }
                    });
                  }

                  final actionButtons = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Print Invoice',
                        icon: const Icon(
                          Icons.print_rounded,
                          size: 20,
                          color: Color(0xFF1152D4),
                        ),
                        onPressed: () {
                          PdfService.generateInvoicePdf(
                            party: party!,
                            invoice: inv,
                            items: invItems,
                            context: context,
                          );
                        },
                      ),
                      IconButton(
                        tooltip: 'Share Invoice PDF',
                        icon: const Icon(
                          Icons.share_outlined,
                          size: 19,
                          color: Color(0xFF1152D4),
                        ),
                        onPressed: () {
                          PdfService.generateInvoicePdf(
                            party: party!,
                            invoice: inv,
                            items: invItems,
                            share: true,
                          );
                        },
                      ),
                      if (_userRole != 'SALESMAN')
                        IconButton(
                          tooltip: loc?.editInvoice ?? 'Edit Invoice',
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () async {
                            await Navigator.pushNamed(
                              context,
                              AppRoutes.transactionEdit,
                              arguments: txId,
                            );
                            setState(() => loading = true);
                            await _load();
                          },
                        ),
                      if (_userRole != 'SALESMAN')
                        IconButton(
                          tooltip: 'Delete Invoice',
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.red,
                          ),
                          onPressed: () => _deleteTransaction(txId),
                        ),
                    ],
                  );

                  return AppCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: toggleExpand,
                          borderRadius: BorderRadius.vertical(
                            top: const Radius.circular(12),
                            bottom: Radius.circular(isExpanded ? 0 : 12),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 12 : 16,
                              vertical: 12,
                            ),
                            child: isMobile
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                isExpanded
                                                    ? Icons
                                                          .keyboard_arrow_down_rounded
                                                    : Icons
                                                          .keyboard_arrow_right_rounded,
                                                color: const Color(0xFF1152D4),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: badgeColor.withValues(
                                                    alpha: 0.12,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  badgeLabel,
                                                  style: TextStyle(
                                                    color: badgeColor,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Bill #$billNoDisplay',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '${isReturn ? "- " : ""}Rs ${CurrencyFormatter.format(billTotal)}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: isReturn
                                                  ? Colors.deepOrange
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '${invItems.length} ${invItems.length == 1 ? "Product" : "Products"} (Qty: ${_formatCleanQty(totalQty)}) • Tap for items',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF1152D4),
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            dateDisplay.split(',').first,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.black54,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Divider(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: actionButtons,
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      SizedBox(
                                        width: 28,
                                        child: Icon(
                                          isExpanded
                                              ? Icons
                                                    .keyboard_arrow_down_rounded
                                              : Icons
                                                    .keyboard_arrow_right_rounded,
                                          color: const Color(0xFF1152D4),
                                          size: 22,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 115,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: badgeColor.withValues(
                                                alpha: 0.12,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              badgeLabel,
                                              style: TextStyle(
                                                color: badgeColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          'Bill #$billNoDisplay',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          dateDisplay,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(
                                                  0xFF1152D4,
                                                ).withValues(alpha: 0.08),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '${invItems.length} ${invItems.length == 1 ? "Product" : "Products"} (Qty: ${_formatCleanQty(totalQty)})',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF1152D4),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${isReturn ? "- " : ""}Rs ${CurrencyFormatter.format(billTotal)}',
                                              textAlign: TextAlign.right,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: isReturn
                                                    ? Colors.deepOrange
                                                    : Colors.black87,
                                              ),
                                            ),
                                            if (labour > 0.009 ||
                                                transport > 0.009)
                                              Text(
                                                'L: ${CurrencyFormatter.format(labour)} | T: ${CurrencyFormatter.format(transport)}',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Colors.blueGrey,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      SizedBox(
                                        width: 170,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: actionButtons,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        if (isExpanded)
                          _buildExpandedInvoiceItemsPanel(inv, isMobile),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _ledgerTableContainer(BuildContext context, {required Widget child}) {
    return AppCard(padding: const EdgeInsets.all(12), child: child);
  }
}
