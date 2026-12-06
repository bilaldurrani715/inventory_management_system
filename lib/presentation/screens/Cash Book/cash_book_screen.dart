import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

import 'package:inventory_management_system/data/daos/cash_book_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/presentation/screens/Cash Book/widgets/cash_in_out_bottom_sheet.dart';
import 'package:inventory_management_system/presentation/screens/Cash Book/widgets/account_transfer_dialog.dart';
import 'package:inventory_management_system/services/cash_book_pdf_service.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

class _CurrencyWrapper {
  String format(dynamic v) => CurrencyFormatter.format((v as num?)?.toDouble());
}

final _currency = _CurrencyWrapper();

/* ========================= CASH BOOK SCREEN ========================= */

class CashBookScreen extends StatefulWidget {
  const CashBookScreen({super.key});

  @override
  State<CashBookScreen> createState() => _CashBookScreenState();
}

class _CashBookScreenState extends State<CashBookScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  double cashIn = 0;
  double cashOut = 0;
  double balance = 0;
  double cashInHand = 0;
  double bankBalance = 0;
  List<Map<String, dynamic>> bankAccounts = [];

  List<Map<String, dynamic>> entries = [];
  bool loading = true;

  String filterType = 'all'; // all | in | out
  DateTime? singleDate;
  DateTimeRange? range;

  @override
  void initState() {
    super.initState();
    _load();
    CloudSyncService().syncFinishedTrigger.addListener(_load);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_load);
    super.dispose();
  }

  /* ========================= DATA ========================= */

  Future<void> _load() async {
    DateTime? from;
    DateTime? to;

    if (singleDate != null) {
      from = DateTime(singleDate!.year, singleDate!.month, singleDate!.day);
      to = DateTime(
        singleDate!.year,
        singleDate!.month,
        singleDate!.day,
        23,
        59,
        59,
      );
    } else if (range != null) {
      from = range!.start;
      to = DateTime(
        range!.end.year,
        range!.end.month,
        range!.end.day,
        23,
        59,
        59,
      );
    }

    final businessId = await UserDao.getActiveBusinessId();
    final summary = await CashBookDao.getSummary(
      businessId: businessId,
      from: from,
      to: to,
    );
    entries = await CashBookDao.getEntries(
      businessId: businessId,
      type: filterType == 'all' ? null : filterType,
      from: from,
      to: to,
    );

    if (!mounted) return;
    setState(() {
      cashIn = (summary['in'] as num?)?.toDouble() ?? 0.0;
      cashOut = (summary['out'] as num?)?.toDouble() ?? 0.0;
      balance = (summary['balance'] as num?)?.toDouble() ?? 0.0;
      cashInHand = (summary['cash_in_hand'] as num?)?.toDouble() ?? 0.0;
      bankBalance = (summary['bank_balance'] as num?)?.toDouble() ?? 0.0;
      bankAccounts = (summary['bank_accounts'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];
      loading = false;
    });
  }

  void _clearAllFilters() {
    setState(() {
      filterType = 'all';
      singleDate = null;
      range = null;
    });
    _load();
  }

  void _setToday() {
    setState(() {
      singleDate = DateTime.now();
      range = null;
    });
    _load();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: range ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 7)),
            end: DateTime.now(),
          ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        range = picked;
        singleDate = null;
      });
      _load();
    }
  }

  Future<void> _generateStatement({bool share = false}) async {
    DateTime? from;
    DateTime? to;

    if (singleDate != null) {
      from = DateTime(singleDate!.year, singleDate!.month, singleDate!.day);
      to = DateTime(
        singleDate!.year,
        singleDate!.month,
        singleDate!.day,
        23,
        59,
        59,
      );
    } else if (range != null) {
      from = range!.start;
      to = DateTime(
        range!.end.year,
        range!.end.month,
        range!.end.day,
        23,
        59,
        59,
      );
    }

    await CashBookPdfService.generateStatementPdf(
      context: context,
      entries: entries,
      cashIn: cashIn,
      cashOut: cashOut,
      balance: balance,
      cashInHand: cashInHand,
      bankBalance: bankBalance,
      filterType: filterType,
      startDate: from,
      endDate: to,
      share: share,
    );
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;
        final loc = AppLocalizations.of(context);

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    loc?.cashBook ?? 'Cash Book',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1E293B),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF4444)),
                      tooltip: loc?.statementPreview ?? 'Statement Preview',
                      onPressed: () => _generateStatement(),
                    ),
                  ],
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.cashBook),
          // Only show bottom navigation action bar on mobile screens
          bottomNavigationBar: showSidebar
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            onPressed: () => CashInOutBottomSheet.show(context, isCashIn: true, onSaved: _load),
                            icon: const Icon(Icons.south_west_rounded, size: 16),
                            label: Text(
                              loc?.cashIn ?? 'Cash In',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4F46E5),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            onPressed: () => AccountTransferDialog.show(context, onSaved: _load),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                            label: Text(
                              loc?.transfer ?? 'Transfer',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            onPressed: () => CashInOutBottomSheet.show(context, isCashIn: false, onSaved: _load),
                            icon: const Icon(Icons.north_east_rounded, size: 16),
                            label: Text(
                              loc?.cashOut ?? 'Cash Out',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.cashBook),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.all(width < 600 ? 16 : 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // HEADER ROW FOR DESKTOP
                              if (showSidebar) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          loc?.cashBook ?? 'Cash Book',
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Daily cash flow, expenses & ledger settlement tracking',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: const Color(0xFF1E293B),
                                            backgroundColor: Colors.white,
                                            side: BorderSide(color: Colors.grey.shade300),
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 0,
                                          ),
                                          onPressed: () => _generateStatement(),
                                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18, color: Color(0xFFEF4444)),
                                          label: Text(
                                            loc?.statementReport ?? 'Statement / Report',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF4F46E5),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 1,
                                          ),
                                          onPressed: () => AccountTransferDialog.show(context, onSaved: _load),
                                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                                          label: Text(
                                            loc?.transfer ?? 'Transfer',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF10B981),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 1,
                                          ),
                                          onPressed: () => CashInOutBottomSheet.show(context, isCashIn: true, onSaved: _load),
                                          icon: const Icon(Icons.south_west_rounded, size: 18),
                                          label: Text(
                                            loc?.cashIn ?? 'Cash In',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFFEF4444),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 1,
                                          ),
                                          onPressed: () => CashInOutBottomSheet.show(context, isCashIn: false, onSaved: _load),
                                          icon: const Icon(Icons.north_east_rounded, size: 18),
                                          label: Text(
                                            loc?.cashOut ?? 'Cash Out',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                              ],

                              // SUMMARY CARDS
                              _SummaryCards(
                                cashIn: cashIn,
                                cashOut: cashOut,
                                balance: balance,
                                cashInHand: cashInHand,
                                bankBalance: bankBalance,
                                bankAccounts: bankAccounts,
                                isMobile: width < 600,
                              ),

                              const SizedBox(height: 20),

                              // FILTERS BAR
                              _buildFilterBar(),

                              const SizedBox(height: 16),

                              // TRANSACTIONS LIST
                              _table(),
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

  Widget _buildFilterBar() {
    final loc = AppLocalizations.of(context);
    final hasFilters = filterType != 'all' || singleDate != null || range != null;

    String dateLabel = 'Date Filter';
    if (singleDate != null) {
      dateLabel = singleDate!.day == DateTime.now().day &&
              singleDate!.month == DateTime.now().month &&
              singleDate!.year == DateTime.now().year
          ? (loc?.today ?? 'Today')
          : '${singleDate!.day}/${singleDate!.month}/${singleDate!.year}';
    } else if (range != null) {
      dateLabel = '${range!.start.day}/${range!.start.month} - ${range!.end.day}/${range!.end.month}';
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Segmented Tabs: All, In, Out
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                _filterSegment(label: loc?.all ?? 'All', value: 'all'),
                _filterSegment(label: loc?.inWord ?? 'Cash In', value: 'in'),
                _filterSegment(label: loc?.outWord ?? 'Cash Out', value: 'out'),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // Today Button
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: singleDate != null ? AppColors.primary : Colors.grey.shade700,
              backgroundColor: singleDate != null ? AppColors.primary.withOpacity(0.08) : Colors.white,
              side: BorderSide(
                color: singleDate != null ? AppColors.primary : Colors.grey.shade300,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: _setToday,
            icon: const Icon(Icons.today_rounded, size: 16),
            label: Text(loc?.today ?? 'Today', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),

          const SizedBox(width: 8),

          // Custom Date Range Picker
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: range != null ? AppColors.primary : Colors.grey.shade700,
              backgroundColor: range != null ? AppColors.primary.withOpacity(0.08) : Colors.white,
              side: BorderSide(
                color: range != null ? AppColors.primary : Colors.grey.shade300,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: _pickDateRange,
            icon: const Icon(Icons.date_range_rounded, size: 16),
            label: Text(
              range != null ? dateLabel : (loc?.selectRange ?? 'Select Range'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),

          if (hasFilters) ...[
            const SizedBox(width: 8),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.red.shade600,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              onPressed: _clearAllFilters,
              icon: const Icon(Icons.close_rounded, size: 16),
              label: Text(loc?.clearBtn ?? 'Clear', style: const TextStyle(fontSize: 13)),
            ),
          ],

          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1E293B),
              backgroundColor: Colors.white,
              side: BorderSide(color: Colors.grey.shade300),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: () => _generateStatement(),
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFFEF4444)),
            label: Text(AppLocalizations.of(context)?.statement ?? 'Statement', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _filterSegment({required String label, required String value}) {
    final isSelected = filterType == value;
    return GestureDetector(
      onTap: () {
        setState(() => filterType = value);
        _load();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? const Color(0xFF0F172A) : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }

  void _showLumpSumBreakdown(BuildContext context, Map<String, dynamic> e) {
    final double totalAmount = (e['amount'] as num?)?.toDouble() ?? 0.0;
    final bool isIn = e['type'] == 'in';
    final String paymentType = (e['payment_type']?.toString() ?? 'cash').toUpperCase();
    final String paymentDate = e['created_at']?.toString().split('T').first ?? '';
    final List settlementItems = (e['settlement_items'] as List?) ?? [];
    final String partyName = e['party_name']?.toString() ?? '';

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                child: const Icon(Icons.receipt_long_rounded, color: Colors.blue, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Lump Sum Settlement',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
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
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: (isIn ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isIn ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withOpacity(0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isIn ? 'Total Received' : 'Total Paid',
                              style: const TextStyle(fontSize: 12, color: Colors.black54),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                paymentType,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rs ${_currency.format(totalAmount)}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: isIn ? const Color(0xFF059669) : const Color(0xFFDC2626),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Date: $paymentDate${partyName.isNotEmpty ? '  |  Party: $partyName' : ''}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        if (e['note'] != null && e['note'].toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${loc?.noteOptional ?? "Note"}: ${e['note']}',
                            style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.black87),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Text(
                    'Bills Paid Against This Payment (${settlementItems.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),

                  if (settlementItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(AppLocalizations.of(context)?.noIndividualBillBreakdownAvailable ?? 'No individual bill breakdown available.', style: const TextStyle(color: Colors.grey)),
                    )
                  else
                    ...settlementItems.map((item) {
                      final itemMap = item as Map<String, dynamic>;
                      final billNo = itemMap['bill_no']?.toString() ?? '-';
                      final paidAmt = (itemMap['paid_amount'] as num?)?.toDouble() ?? 0.0;
                      final billTotal = (itemMap['bill_total'] as num?)?.toDouble() ?? 0.0;
                      final billDate = itemMap['bill_date']?.toString().split('T').first ?? '';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                                      billNo.startsWith('Bill') || billNo.startsWith('Invoice') || billNo.startsWith('Advance') ? billNo : 'Bill #$billNo',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    if (billTotal > 0) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        '(Total: Rs ${_currency.format(billTotal)})',
                                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                    ],
                                  ],
                                ),
                                if (billDate.isNotEmpty)
                                  Text(
                                    'Date: $billDate',
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(AppLocalizations.of(context)?.paidAmount ?? 'Paid Amount', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                Text(
                                  'Rs ${_currency.format(paidAmt)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF059669),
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(loc?.close ?? 'Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _table() {
    if (entries.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context)?.noCashEntries ?? 'No cash entries found',
                style: TextStyle(fontSize: 16, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: entries.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
          itemBuilder: (_, i) {
              final e = entries[i];
              final isIn = e['type'] == 'in';
              final bool isLumpSum = e['is_lump_sum'] == true;

              final String party = e['party_name']?.toString() ?? '';
              final String source = e['source']?.toString() ?? '';
              final String txType = e['transaction_type']?.toString() ?? '';
              final String billNo = e['bill_no']?.toString() ?? '';
              final String paymentType = (e['payment_type']?.toString() ?? 'cash').toUpperCase();
              final String bankName = e['bank_name']?.toString() ?? '';
              final String ref = e['transaction_ref']?.toString() ?? '';

              String titleText;
              String? subtitleText;
              String? badgeTag;
              Color badgeColor = Colors.blue;

              if (isLumpSum) {
                final count = (e['settlement_items'] as List?)?.length ?? 1;
                titleText = party.isNotEmpty ? party : (loc?.lumpSumSettlement ?? 'Lump Sum Settlement');
                subtitleText = '${loc?.lumpSum ?? "Lump Sum Payment"} • $count ${loc?.items ?? "Bills"}';
                badgeTag = loc?.lumpSum ?? 'Lump Sum';
                badgeColor = const Color(0xFF2563EB);
              } else if (source == 'expense' || txType == 'expense') {
                titleText = billNo.isNotEmpty ? billNo : (ref.isNotEmpty ? ref : (loc?.expense ?? 'Expense'));
                subtitleText = loc?.expenseEntry ?? 'Expense Entry';
                badgeTag = loc?.expense ?? 'Expense';
                badgeColor = const Color(0xFFD97706);
              } else if (source == 'investor' || txType.startsWith('investor')) {
                titleText = party.isNotEmpty ? party : (billNo.isNotEmpty ? billNo : (loc?.investor ?? 'Investor'));
                subtitleText = isIn ? (loc?.investmentDeposit ?? 'Investment Deposit') : (loc?.investorReturnPayout ?? 'Investor Return / Payout');
                badgeTag = loc?.investor ?? 'Investor';
                badgeColor = const Color(0xFF7C3AED);
              } else if (party.isNotEmpty) {
                titleText = party;
                subtitleText = billNo.isNotEmpty && billNo != 'Opening Balance' ? 'Bill #$billNo' : null;
                badgeTag = isIn ? (loc?.customer ?? 'Customer') : (loc?.supplier ?? 'Supplier');
                badgeColor = isIn ? const Color(0xFF059669) : const Color(0xFFEA580C);
              } else if (source == 'direct' || txType == 'cash_in' || txType == 'cash_out') {
                titleText = billNo.isNotEmpty ? billNo : (isIn ? (loc?.directCashInflow ?? 'Direct Cash Inflow') : (loc?.directCashOutflow ?? 'Direct Cash Outflow'));
                subtitleText = ref.isNotEmpty ? ref : null;
                badgeTag = loc?.direct ?? 'Direct';
                badgeColor = const Color(0xFF0D9488);
              } else {
                titleText = billNo.isNotEmpty ? billNo : (txType.isNotEmpty ? txType : (isIn ? (loc?.cashIn ?? 'Cash In') : (loc?.cashOut ?? 'Cash Out')));
                subtitleText = ref.isNotEmpty ? ref : null;
              }

              final isBank = paymentType == 'BANK';
              final color = isIn ? const Color(0xFF10B981) : const Color(0xFFEF4444);

              return InkWell(
                onTap: isLumpSum ? () => _showLumpSumBreakdown(context, e) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // Direction Avatar
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                          color: color,
                          size: 20,
                        ),
                      ),

                      const SizedBox(width: 14),

                      // Title & Badges
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    titleText,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: Color(0xFF0F172A),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (badgeTag != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      badgeTag,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: badgeColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                                if (isBank) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4F46E5).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.account_balance, size: 10, color: Color(0xFF4F46E5)),
                                        const SizedBox(width: 3),
                                        Text(
                                          bankName.isNotEmpty ? bankName : 'Bank',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Color(0xFF4F46E5),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Builder(
                              builder: (_) {
                                final note = e['note']?.toString().trim();
                                final baseSub = subtitleText ?? (isIn ? 'Received' : 'Paid');
                                final displaySub = (note != null && note.isNotEmpty) ? '$baseSub • Note: $note' : baseSub;
                                return Text(
                                  displaySub,
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Amount & Date on Right
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${isIn ? '+' : '-'} Rs ${_currency.format(e['amount'])}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: color,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                e['created_at'].toString().split('T').first,
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                              ),
                              if (isLumpSum) ...[
                                const SizedBox(width: 4),
                                Icon(Icons.chevron_right_rounded, size: 16, color: Colors.grey.shade400),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
  }
}

/* ========================= SUMMARY CARDS ========================= */

class _SummaryCards extends StatelessWidget {
  final double cashIn;
  final double cashOut;
  final double balance;
  final double cashInHand;
  final double bankBalance;
  final List<Map<String, dynamic>> bankAccounts;
  final bool isMobile;

  const _SummaryCards({
    required this.cashIn,
    required this.cashOut,
    required this.balance,
    required this.cashInHand,
    required this.bankBalance,
    required this.bankAccounts,
    required this.isMobile,
  });

  void _showBankBreakdown(BuildContext context) {
    final loc = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.account_balance_rounded, color: Color(0xFF4F46E5), size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Bank Accounts Balance',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: bankAccounts.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(AppLocalizations.of(context)?.noBankAccountsFound ?? 'No bank accounts found', style: const TextStyle(color: Colors.grey)),
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: bankAccounts.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final acc = bankAccounts[index];
                            final double bal = (acc['balance'] as num?)?.toDouble() ?? 0.0;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4F46E5).withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.account_balance, color: Color(0xFF4F46E5), size: 18),
                              ),
                              title: Text(
                                acc['bank_name']?.toString() ?? 'Bank',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: Text(
                                '${acc['account_title'] ?? ''} • ${acc['account_number'] ?? ''}',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                              ),
                              trailing: Text(
                                'Rs ${_currency.format(bal)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Bank Funds',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            Text(
                              'Rs ${_currency.format(bankBalance)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(loc?.close ?? 'Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    if (isMobile) {
      return Column(
        children: [
          // Current Liquidity Row
          Row(
            children: [
              Expanded(
                child: _card(
                  context,
                  label: loc?.cashInHand ?? 'Cash In Hand',
                  subtitle: loc?.physicalCash ?? 'Physical Cash',
                  value: cashInHand,
                  icon: Icons.payments_rounded,
                  accentColor: const Color(0xFF0D9488),
                  bgColor: const Color(0xFFF0FDFA),
                  isCompact: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _card(
                  context,
                  label: loc?.bank ?? 'Bank Balance',
                  subtitle: '${bankAccounts.length} ${loc?.accs ?? "Accs"}',
                  value: bankBalance,
                  icon: Icons.account_balance_rounded,
                  accentColor: const Color(0xFF4F46E5),
                  bgColor: const Color(0xFFEEF2FF),
                  onTap: bankAccounts.isNotEmpty ? () => _showBankBreakdown(context) : null,
                  isCompact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Period Flow Row
          Row(
            children: [
              Expanded(
                child: _card(
                  context,
                  label: loc?.cashIn ?? 'Cash In',
                  value: cashIn,
                  icon: Icons.south_west_rounded,
                  accentColor: const Color(0xFF10B981),
                  bgColor: const Color(0xFFECFDF5),
                  isCompact: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _card(
                  context,
                  label: loc?.cashOut ?? 'Cash Out',
                  value: cashOut,
                  icon: Icons.north_east_rounded,
                  accentColor: const Color(0xFFEF4444),
                  bgColor: const Color(0xFFFEF2F2),
                  isCompact: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _card(
                  context,
                  label: loc?.balance ?? 'Net Flow',
                  value: balance,
                  icon: Icons.swap_vert_rounded,
                  accentColor: balance >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                  bgColor: const Color(0xFFF1F5F9),
                  isCompact: true,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        // Top Row: Current Balances (Cash in Hand & Bank Accounts)
        Row(
          children: [
            Expanded(
              child: _card(
                context,
                label: loc?.cashInHand ?? 'Cash In Hand',
                subtitle: loc?.currentPhysicalCashBalance ?? 'Current physical cash balance',
                value: cashInHand,
                icon: Icons.payments_rounded,
                accentColor: const Color(0xFF0D9488),
                bgColor: const Color(0xFFF0FDFA),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _card(
                context,
                label: loc?.bank ?? 'Bank Accounts Balance',
                subtitle: bankAccounts.isEmpty
                    ? 'No bank accounts linked'
                    : '${bankAccounts.length} Account${bankAccounts.length == 1 ? '' : 's'} • Tap for breakdown',
                value: bankBalance,
                icon: Icons.account_balance_rounded,
                accentColor: const Color(0xFF4F46E5),
                bgColor: const Color(0xFFEEF2FF),
                onTap: bankAccounts.isNotEmpty ? () => _showBankBreakdown(context) : null,
                trailingBadge: bankAccounts.isNotEmpty
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4F46E5).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Details',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4F46E5)),
                            ),
                            SizedBox(width: 3),
                            Icon(Icons.chevron_right_rounded, size: 14, color: Color(0xFF4F46E5)),
                          ],
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Bottom Row: Period Flow (In, Out, Net)
        Row(
          children: [
            Expanded(
              child: _card(
                context,
                label: loc?.cashIn ?? 'Total Cash In',
                subtitle: loc?.periodReceipts ?? 'Period receipts',
                value: cashIn,
                icon: Icons.south_west_rounded,
                accentColor: const Color(0xFF10B981),
                bgColor: const Color(0xFFECFDF5),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _card(
                context,
                label: loc?.cashOut ?? 'Total Cash Out',
                subtitle: loc?.periodPayments ?? 'Period payments',
                value: cashOut,
                icon: Icons.north_east_rounded,
                accentColor: const Color(0xFFEF4444),
                bgColor: const Color(0xFFFEF2F2),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _card(
                context,
                label: loc?.balance ?? 'Net Cash Flow',
                subtitle: loc?.periodNetInOut ?? 'Period net (In - Out)',
                value: balance,
                icon: Icons.swap_vert_rounded,
                accentColor: balance >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                bgColor: const Color(0xFFF1F5F9),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _card(
    BuildContext context, {
    required String label,
    String? subtitle,
    required double value,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
    VoidCallback? onTap,
    Widget? trailingBadge,
    bool isCompact = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(isCompact ? 10 : 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(isCompact ? 8 : 10),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor, size: isCompact ? 18 : 22),
              ),
              SizedBox(width: isCompact ? 8 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: isCompact ? 11 : 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (trailingBadge != null && !isCompact) trailingBadge,
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rs ${_currency.format(value)}',
                      style: TextStyle(
                        fontSize: isCompact ? 13 : 18,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && !isCompact) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
