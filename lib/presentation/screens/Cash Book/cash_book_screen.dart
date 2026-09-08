import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/data/daos/cash_book_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_segmented_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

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
  double cashIn = 0;
  double cashOut = 0;
  double balance = 0;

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
      cashIn = summary['in']!;
      cashOut = summary['out']!;
      balance = summary['balance']!;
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

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(AppLocalizations.of(context)?.cashBook ?? 'Cash Book', style: const TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.cashBook),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.cashBook),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showSidebar) ...[
                              Text(AppLocalizations.of(context)?.cashBook ?? 'Cash Book', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 16),
                            ],

                            _SummaryCards(
                              cashIn: cashIn,
                              cashOut: cashOut,
                              balance: balance,
                              isMobile: width < 600,
                            ),

                            const SizedBox(height: 24),

                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                spacing: 12,
                                children: _filterWidgets(),
                              ),
                            ),

                            const SizedBox(height: 16),

                            Expanded(child: _table()),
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

  List<Widget> _filterWidgets() => [
    _typeFilter(),
    AppButton(
      text: AppLocalizations.of(context)?.today ?? 'Today',
      onPressed: _setToday,
      variant: AppButtonVariant.outline,
    ),
    if (filterType != 'all' || singleDate != null || range != null)
      AppButton(
        text: AppLocalizations.of(context)?.clearBtn ?? 'Clear',
        icon: Icons.clear,
        variant: AppButtonVariant.text,
        onPressed: _clearAllFilters,
      ),
  ];

  Widget _typeFilter() {
    return AppSegmentedButton<String>(
      selected: {filterType},
      segments: [
        ButtonSegment(value: 'all', label: Text(AppLocalizations.of(context)?.all ?? 'All')),
        ButtonSegment(value: 'in', label: Text(AppLocalizations.of(context)?.inWord ?? 'In')),
        ButtonSegment(value: 'out', label: Text(AppLocalizations.of(context)?.outWord ?? 'Out')),
      ],
      onSelectionChanged: (value) {
        setState(() => filterType = value);
        _load();
      },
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
                      color: (isIn ? AppColors.success : Theme.of(context).colorScheme.error).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isIn ? AppColors.success : Theme.of(context).colorScheme.error).withOpacity(0.2),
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
                            color: isIn ? AppColors.success : Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Date: $paymentDate${partyName.isNotEmpty ? '  |  Party: $partyName' : ''}',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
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
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('No individual bill breakdown available.', style: TextStyle(color: Colors.grey)),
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
                                const Text('Paid Amount', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                Text(
                                  'Rs ${_currency.format(paidAmt)}',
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _table() {
    final scheme = Theme.of(context).colorScheme;
    if (entries.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context)?.noCashEntries ?? 'No cash entries'));
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          itemCount: entries.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final e = entries[i];
            final isIn = e['type'] == 'in';
            final bool isLumpSum = e['is_lump_sum'] == true;

            String subtitleText;
            if (isLumpSum) {
              final party = e['party_name'] ?? '';
              final count = (e['settlement_items'] as List?)?.length ?? 1;
              subtitleText = 'Lump Sum Payment ${party.isNotEmpty ? '($party)' : ''} • $count Bills';
            } else {
              subtitleText = e['transaction_type'] ?? (AppLocalizations.of(context)?.cashWord ?? 'Cash');
            }

            return ListTile(
              onTap: isLumpSum ? () => _showLumpSumBreakdown(context, e) : null,
              leading: Icon(
                isIn ? Icons.call_received : Icons.call_made,
                color: isIn ? AppColors.success : scheme.error,
              ),
              title: Row(
                children: [
                  Text(
                    'Rs ${_currency.format(e['amount'])}',
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (isLumpSum) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Lump Sum',
                        style: TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: Text(subtitleText),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e['created_at'].toString().split('T').first,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  if (isLumpSum) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCards extends StatelessWidget {
  final double cashIn;
  final double cashOut;
  final double balance;
  final bool isMobile;

  const _SummaryCards({
    required this.cashIn,
    required this.cashOut,
    required this.balance,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    if (isMobile) {
      return Column(
        children: [
          _stat(context, AppLocalizations.of(context)?.cashIn ?? 'Cash In', cashIn, true),
          const SizedBox(height: 12),
          _stat(context, AppLocalizations.of(context)?.cashOut ?? 'Cash Out', cashOut, false),
          const SizedBox(height: 12),
          _stat(context, AppLocalizations.of(context)?.balance ?? 'Balance', balance, balance >= 0),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: _stat(context, AppLocalizations.of(context)?.cashIn ?? 'Cash In', cashIn, true)),
        const SizedBox(width: 16),
        Expanded(child: _stat(context, AppLocalizations.of(context)?.cashOut ?? 'Cash Out', cashOut, false)),
        const SizedBox(width: 16),
        Expanded(child: _stat(context, AppLocalizations.of(context)?.balance ?? 'Balance', balance, balance >= 0)),
      ],
    );
  }

  Widget _stat(
    BuildContext context,
    String label,
    double value,
    bool isPositive,
  ) {
    final theme = Theme.of(context);
    final color = isPositive ? AppColors.success : theme.colorScheme.error;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            'Rs ${_currency.format(value)}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
