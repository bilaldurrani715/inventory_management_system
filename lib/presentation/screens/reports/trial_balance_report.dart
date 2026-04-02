import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/reports_dao.dart';
import 'package:provider/provider.dart';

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
  double totalDebit = 0;
  double totalCredit = 0;

  Future<void> load({required int businessId}) async {
    loading = true;
    notifyListeners();

    rows = (await ReportDao.fetchTrialBalance(
      businessId: businessId,
    )).cast<TrialBalanceRow>();

    totalDebit = rows.fold(0, (s, e) => s + e.debit);
    totalCredit = rows.fold(0, (s, e) => s + e.credit);

    loading = false;
    notifyListeners();
  }
}


/* ========================= SCREEN ========================= */

class TrialBalanceReport extends StatelessWidget {
  const TrialBalanceReport({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TrialBalanceViewModel()..load(businessId: 1),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bool showSidebar = width >= kTabletWidth;

          return Scaffold(
            appBar: showSidebar
                ? null
                : AppBar(
                    title: const Text('Trial Balance', style: TextStyle(fontWeight: FontWeight.bold)),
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
                if (showSidebar)
                  const Sidebar(activeRoute: AppRoutes.reports),

                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(width < 600 ? 12 : 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showSidebar)
                          PageHeader(
                            title: 'Trial Balance',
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

/* ========================= HEADER ========================= */

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(width: 8),
        const Text(
          'Trial Balance',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
      ],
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
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: AppPaginatedTable<TrialBalanceRow>(
              headingRowColor: WidgetStateProperty.all(
                scheme.surfaceContainerHighest,
              ),
              items: vm.rows,
              columns: [
                DataColumn(
                  label: Text(
                    'Ledger',
                    style: textTheme.labelLarge,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Debit',
                    style: textTheme.labelLarge,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Credit',
                    style: textTheme.labelLarge,
                  ),
                ),
              ],
              buildRow: (r) => DataRow(
                cells: [
                  DataCell(Text(r.accountName)),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        r.debit == 0
                            ? ''
                            : r.debit.toStringAsFixed(2),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        r.credit == 0
                            ? ''
                            : r.credit.toStringAsFixed(2),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ],
              ),
              footerRows: [
                DataRow(
                  color: WidgetStateProperty.all(
                    scheme.primary.withOpacity(0.05),
                  ),
                  cells: [
                    DataCell(
                      Text(
                        'TOTAL',
                        style: textTheme.titleSmall!
                            .copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataCell(
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          vm.totalDebit.toStringAsFixed(2),
                          style: textTheme.titleSmall!
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    DataCell(
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          vm.totalCredit.toStringAsFixed(2),
                          style: textTheme.titleSmall!
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
