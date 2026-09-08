import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/data/daos/reports_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

class _CurrencyWrapper {
  String format(dynamic v) => CurrencyFormatter.format((v as num?)?.toDouble());
}

final _currency = _CurrencyWrapper();

enum CashFlowStatType { income, expense, net }

/* ========================= CASH FLOW REPORT ========================= */

class CashFlowReportScreen extends StatefulWidget {
  const CashFlowReportScreen({super.key});

  @override
  State<CashFlowReportScreen> createState() => _CashFlowReportScreenState();
}

class _CashFlowReportScreenState extends State<CashFlowReportScreen> {
  double cashIn = 0;
  double cashOut = 0;
  double balance = 0;
  bool loading = true;

  DateTimeRange? range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /* ========================= DATA ========================= */

  Future<void> _load() async {
    setState(() => loading = true);

    final businessId = await UserDao.getActiveBusinessId();
    final data = await ReportDao.cashFlow(
      businessId: businessId,
      from: range?.start,
      to: range?.end,
    );

    if (!mounted) return;
    setState(() {
      cashIn = data['in']!;
      cashOut = data['out']!;
      balance = data['balance']!;
      loading = false;
    });
  }

  /* ========================= DATE ========================= */

  Future<void> _pickRange() async {
    final now = DateTime.now();

    final picked = await showDateRangePicker(
      context: context,
      initialEntryMode: DatePickerEntryMode.calendar,
      firstDate: DateTime(2010),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          range ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
      helpText: 'Select period',
      confirmText: 'APPLY',
      cancelText: 'CANCEL',
    );

    if (picked != null) {
      setState(() => range = picked);
      _load();
    }
  }

  void _clearRange() {
    setState(() => range = null);
    _load();
  }

  String _rangeLabel() {
    if (range == null) return 'All Time';
    return '${_fmt(range!.start)} → ${_fmt(range!.end)}';
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    AppLocalizations.of(context)?.cashFlow ?? 'Cash Flow',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.reports),

          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.reports),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 12 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showSidebar)
                              PageHeader(
                                onBack: () => Navigator.pop(context),
                                title: AppLocalizations.of(context)?.cashFlow ?? 'Cash Flow',
                                subtitle: _rangeLabel(),
                              )
                            else
                              Text(
                                _rangeLabel(),
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            const SizedBox(height: 16),

                            /// FILTERS (RESPONSIVE)
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: _filterWidgets(),
                            ),

                            const SizedBox(height: 24),

                            /// STATS (RESPONSIVE)
                            LayoutBuilder(
                              builder: (_, c) {
                                final isSmall = c.maxWidth < 600;

                                if (isSmall) {
                                  return Column(
                                    children: [
                                      _stat(
                                        'Cash In',
                                        cashIn,
                                        type: CashFlowStatType.income,
                                      ),
                                      const SizedBox(height: 12),
                                      _stat(
                                        'Cash Out',
                                        cashOut,
                                        type: CashFlowStatType.expense,
                                      ),
                                      const SizedBox(height: 12),
                                      _stat(
                                        'Net Flow',
                                        balance,
                                        type: CashFlowStatType.net,
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(
                                      child: _stat(
                                        'Cash In',
                                        cashIn,
                                        type: CashFlowStatType.income,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _stat(
                                        'Cash Out',
                                        cashOut,
                                        type: CashFlowStatType.expense,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _stat(
                                        'Net Flow',
                                        balance,
                                        type: CashFlowStatType.net,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),

                            const SizedBox(height: 32),

                            /// PIE CHART (AUTO SCALE)
                            Expanded(
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: 1.2,
                                  child: PieChart(
                                    PieChartData(
                                      sectionsSpace: 4,
                                      centerSpaceRadius: width < 600 ? 40 : 60,
                                      sections: [
                                        PieChartSectionData(
                                          value: cashIn == 0 && cashOut == 0
                                              ? 1
                                              : cashIn,
                                          title: cashIn > 0
                                              ? 'In\n${_currency.format(cashIn)}'
                                              : '',
                                          color: scheme.primary,
                                          radius: width < 600 ? 70 : 90,
                                          titleStyle: TextStyle(
                                            color: scheme.onPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: width < 600 ? 10 : 12,
                                          ),
                                        ),
                                        PieChartSectionData(
                                          value: cashIn == 0 && cashOut == 0
                                              ? 1
                                              : cashOut,
                                          title: cashOut > 0
                                              ? 'Out\n${_currency.format(cashOut)}'
                                              : '',
                                          color: scheme.error,
                                          radius: width < 600 ? 60 : 80,
                                          titleStyle: TextStyle(
                                            color: scheme.onError,
                                            fontWeight: FontWeight.bold,
                                            fontSize: width < 600 ? 10 : 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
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

  /* ========================= WIDGETS ========================= */

  List<Widget> _filterWidgets() => [
    AppButton(
      text: _rangeLabel(),
      icon: Icons.date_range,
      variant: AppButtonVariant.outline,
      onPressed: _pickRange,
    ),
    if (range != null)
      AppButton(
        text: AppLocalizations.of(context)?.clearBtn ?? 'Clear',
        variant: AppButtonVariant.text,
        onPressed: _clearRange,
      ),
  ];

  Widget _stat(String label, double value, {required CashFlowStatType type}) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Color resolvedColor;

    switch (type) {
      case CashFlowStatType.income:
        resolvedColor = scheme.primary;
        break;
      case CashFlowStatType.expense:
        resolvedColor = scheme.error;
        break;
      case CashFlowStatType.net:
        resolvedColor = value >= 0 ? scheme.primary : scheme.error;
        break;
    }

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodyMedium!.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Rs ${_currency.format(value)}',
            style: textTheme.titleLarge!.copyWith(
              fontWeight: FontWeight.bold,
              color: resolvedColor,
            ),
          ),
        ],
      ),
    );
  }
}
