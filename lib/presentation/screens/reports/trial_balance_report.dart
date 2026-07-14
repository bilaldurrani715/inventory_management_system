import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/reports_dao.dart';

import 'package:provider/provider.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

import 'package:inventory_management_system/data/models/trial_balance_row.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

/* ========================= MODEL ========================= */

/* ========================= VIEW MODEL ========================= */

class TrialBalanceViewModel extends ChangeNotifier {
  bool loading = true;

  List<TrialBalanceRow> rows = [];
  double totalGrossDebit = 0;
  double totalGrossCredit = 0;
  double totalNetDebit = 0;
  double totalNetCredit = 0;

  Future<void> load({required int businessId}) async {
    loading = true;
    notifyListeners();

    rows = (await ReportDao.fetchTrialBalance(
      businessId: businessId,
    )).cast<TrialBalanceRow>();

    totalGrossDebit = rows.fold(0, (s, e) => s + e.grossDebit);
    totalGrossCredit = rows.fold(0, (s, e) => s + e.grossCredit);
    totalNetDebit = rows.fold(0, (s, e) => s + e.netDebit);
    totalNetCredit = rows.fold(0, (s, e) => s + e.netCredit);

    loading = false;
    notifyListeners();
  }
}

/* ========================= SCREEN ========================= */

class TrialBalanceReport extends StatefulWidget {
  const TrialBalanceReport({super.key});

  @override
  State<TrialBalanceReport> createState() => _TrialBalanceReportState();
}

class _TrialBalanceReportState extends State<TrialBalanceReport> {
  int businessId = 1;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    businessId = await UserDao.getActiveBusinessId();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TrialBalanceViewModel()..load(businessId: businessId),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bool showSidebar = width >= kTabletWidth;

          return Scaffold(
            appBar: showSidebar
                ? null
                : AppBar(
                    title: Text(
                      AppLocalizations.of(context)?.trialBalance ?? 'Trial Balance',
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showSidebar)
                          PageHeader(
                            title: AppLocalizations.of(context)?.trialBalance ?? 'Trial Balance',
                            onBack: () => Navigator.pop(context),
                          ),
                        const SizedBox(height: 20),
                        const Expanded(child: _TrialBalanceTable()),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/* ========================= TABLE ========================= */

class _TrialBalanceTable extends StatelessWidget {
  const _TrialBalanceTable();

  @override
  Widget build(BuildContext context) {
    return Consumer<TrialBalanceViewModel>(
      builder: (_, vm, __) {
        if (vm.loading) {
          return const Center(child: CircularProgressIndicator());
        }

        final scheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return AppCard(
          padding: EdgeInsets.zero,
          child: AppPaginatedTable<TrialBalanceRow>(
            headingRowColor: WidgetStateProperty.all(
              scheme.surfaceContainerHighest,
            ),
            items: vm.rows,
            columns: [
              DataColumn(label: Text(AppLocalizations.of(context)?.ledger ?? 'Ledger', style: textTheme.labelLarge)),
              DataColumn(label: Text(AppLocalizations.of(context)?.grossDebit ?? 'Gross Debit', style: textTheme.labelLarge)),
              DataColumn(label: Text(AppLocalizations.of(context)?.grossCredit ?? 'Gross Credit', style: textTheme.labelLarge)),
              DataColumn(label: Text(AppLocalizations.of(context)?.netDebit ?? 'Net Debit', style: textTheme.labelLarge)),
              DataColumn(label: Text(AppLocalizations.of(context)?.netCredit ?? 'Net Credit', style: textTheme.labelLarge)),
            ],
            buildRow: (r) => DataRow(
              cells: [
                DataCell(Text(r.accountName)),
                DataCell(
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      r.grossDebit == 0 ? '' : r.grossDebit.toStringAsFixed(2),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ),
                DataCell(
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      r.grossCredit == 0 ? '' : r.grossCredit.toStringAsFixed(2),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ),
                DataCell(
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      r.netDebit == 0 ? '' : r.netDebit.toStringAsFixed(2),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ),
                DataCell(
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      r.netCredit == 0 ? '' : r.netCredit.toStringAsFixed(2),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ),
              ],
            ),
            footerRows: [
              DataRow(
                color: WidgetStateProperty.all(
                  scheme.primary.withValues(alpha: 0.05),
                ),
                cells: [
                  DataCell(
                    Text(
                      AppLocalizations.of(context)?.totalUpper ?? 'TOTAL',
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        vm.totalGrossDebit.toStringAsFixed(2),
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        vm.totalGrossCredit.toStringAsFixed(2),
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        vm.totalNetDebit.toStringAsFixed(2),
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        vm.totalNetCredit.toStringAsFixed(2),
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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
}
