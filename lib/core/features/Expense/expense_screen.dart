import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Provider/expense_provider.dart';
import '../../routes/app_routes.dart';
import '../../Models/daily_expense.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/add_expense_dialog.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

/* ========================= EXPENSE SCREEN ========================= */

class ExpenseScreen extends StatelessWidget {
  const ExpenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ExpenseProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.expenses),

          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.expenses),

              Expanded(
                child: Column(
                  children: [
                    _Header(vm: vm),

                    Expanded(
                      child: vm.loading
                          ? const Center(
                        child: CircularProgressIndicator(),
                      )
                          : Padding(
                        padding:
                        EdgeInsets.all(width < 600 ? 12 : 16),
                        child: Column(
                          children: [
                            _TotalCard(total: vm.total),
                            const SizedBox(height: 12),

                            Expanded(
                              child: vm.expenses.isEmpty
                                  ? Center(
                                child: Text(
                                  'No expenses for this date',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              )
                                  : _ExpenseTable(
                                expenses: vm.expenses,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          /* ========================= FAB ========================= */

          floatingActionButton: AppButton(
            text: 'Add Expense',
            icon: Icons.add,
            onPressed: () {
              final provider = context.read<ExpenseProvider>();
              showDialog(
                context: context,
                builder: (_) => AddExpenseDialog(provider: provider),
              );
            },
          ),
        );
      },
    );
  }
}

/* ========================= HEADER ========================= */

class _Header extends StatelessWidget {
  final ExpenseProvider vm;

  const _Header({required this.vm});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Expenses',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          AppButton(
            text: 'Select Date',
            icon: Icons.calendar_today,
            variant: AppButtonVariant.text,
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: vm.selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (picked != null) vm.changeDate(picked);
            },
          ),
        ],
      ),
    );
  }
}

/* ========================= TOTAL CARD ========================= */

class _TotalCard extends StatelessWidget {
  final double total;

  const _TotalCard({required this.total});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total Expense',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'Rs ${total.toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.titleLarge!.copyWith(
              fontWeight: FontWeight.bold,
              color: scheme.error,
            ),
          ),
        ],
      ),
    );
  }
}

/* ========================= TABLE ========================= */

class _ExpenseTable extends StatelessWidget {
  final List<DailyExpense> expenses;

  const _ExpenseTable({required this.expenses});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            columnSpacing: 24,
            headingRowColor: WidgetStateProperty.all(
              Theme.of(context).colorScheme.surfaceVariant,
            ),
            columns: const [
              DataColumn(label: Text('DATE')),
              DataColumn(label: Text('TITLE')),
              DataColumn(label: Text('CATEGORY')),
              DataColumn(label: Text('NOTE')),
              DataColumn(
                numeric: true,
                label: Align(
                  alignment: Alignment.centerRight,
                  child: Text('AMOUNT'),
                ),
              ),
            ],
            rows: expenses.map((e) {
              return DataRow(
                cells: [
                  DataCell(Text(_formatDate(e.expenseDate))),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        e.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(Text(e.category)),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 220),
                      child: Text(
                        e.note ?? '-',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        e.amount.toStringAsFixed(2),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.year}';
  }
}
