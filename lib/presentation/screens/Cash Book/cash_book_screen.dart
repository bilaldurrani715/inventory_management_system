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

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;
final NumberFormat _currency = NumberFormat.decimalPattern('en_PK');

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

            return ListTile(
              leading: Icon(
                isIn ? Icons.call_received : Icons.call_made,
                color: isIn ? AppColors.success : scheme.error,
              ),
              title: Text(
                'Rs ${_currency.format(e['amount'])}',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(e['transaction_type'] ?? (AppLocalizations.of(context)?.cashWord ?? 'Cash')),
              trailing: Text(
                e['created_at'].toString().split('T').first,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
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
