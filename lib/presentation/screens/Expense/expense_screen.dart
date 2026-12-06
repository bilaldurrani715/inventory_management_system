import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

import 'package:inventory_management_system/providers/expense_provider.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/add_expense_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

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
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    AppLocalizations.of(context)?.expenses ?? 'Expenses',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.expenses),
          bottomNavigationBar: showSidebar
              ? null
              : BottomNavigationBar(
                  currentIndex: 2,
                  type: BottomNavigationBarType.fixed,
                  selectedItemColor: const Color(0xFF1152D4),
                  unselectedItemColor: Colors.grey,
                  onTap: (idx) {
                    if (idx == 0) Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
                    if (idx == 1) Navigator.pushReplacementNamed(context, AppRoutes.products);
                    if (idx == 2) Navigator.pushReplacementNamed(context, AppRoutes.expenses);
                    if (idx == 3) Navigator.pushReplacementNamed(context, AppRoutes.transaction);
                    if (idx == 4) Navigator.pushReplacementNamed(context, AppRoutes.settings);
                  },
                  items: [
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.dashboard),
                      label: AppLocalizations.of(context)?.home ?? 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.inventory_2),
                      label: AppLocalizations.of(context)?.items ?? 'Items',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.account_balance_wallet),
                      label: AppLocalizations.of(context)?.expenses ?? 'Expenses',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.add_box),
                      label: AppLocalizations.of(context)?.newTxt ?? 'New',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.settings),
                      label: AppLocalizations.of(context)?.settings ?? 'Settings',
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.expenses),
              Expanded(
                child: Column(
                  children: [
                    if (showSidebar) _Header(vm: vm),
                    if (!showSidebar)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocalizations.of(context)?.overview ?? 'Overview',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: vm.selectedFilter,
                                  icon: const Icon(Icons.calendar_today, size: 16),
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                                  onChanged: (String? newValue) async {
                                    if (newValue != null) {
                                      if (newValue == 'Custom') {
                                        final picked = await showDateRangePicker(
                                          context: context,
                                          firstDate: DateTime(2020),
                                          lastDate: DateTime.now(),
                                        );
                                        if (picked != null) {
                                          vm.applyFilter('Custom', customStart: picked.start, customEnd: picked.end);
                                        }
                                      } else {
                                        vm.applyFilter(newValue);
                                      }
                                    }
                                  },
                                  items: <String>['All Time', 'Today', 'This Week', 'This Month', 'Custom']
                                      .map<DropdownMenuItem<String>>((String value) {
                                    String localizedText = value;
                                    switch (value) {
                                      case 'All Time':
                                        localizedText = AppLocalizations.of(context)?.allTime ?? 'All Time';
                                        break;
                                      case 'Today':
                                        localizedText = AppLocalizations.of(context)?.today ?? 'Today';
                                        break;
                                      case 'This Week':
                                        localizedText = AppLocalizations.of(context)?.thisWeek ?? 'This Week';
                                        break;
                                      case 'This Month':
                                        localizedText = AppLocalizations.of(context)?.thisMonth ?? 'This Month';
                                        break;
                                      case 'Custom':
                                        localizedText = AppLocalizations.of(context)?.custom ?? 'Custom';
                                        break;
                                    }
                                    return DropdownMenuItem<String>(
                                      value: value,
                                      child: Padding(
                                        padding: const EdgeInsets.only(right: 8.0),
                                        child: Text(localizedText),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    Expanded(
                      child: vm.loading
                          ? const Center(child: CircularProgressIndicator())
                          : Padding(
                              padding: EdgeInsets.all(width < 600 ? 12 : 16),
                              child: Column(
                                children: [
                                  _TotalCard(total: vm.total),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: vm.expenses.isEmpty
                                        ? Center(
                                            child: Text(
                                              AppLocalizations.of(context)?.noExpensesForThisPeriod ?? 'No expenses for this period',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodyMedium,
                                            ),
                                          )
                                        : RefreshIndicator(
                                            onRefresh: () => vm.load(),
                                            child: FutureBuilder<String>(
                                              future: UserDao.getUserRole(),
                                              builder: (context, snapshot) {
                                                final role = snapshot.data ?? 'SUPER_ADMIN';
                                                return _ExpenseListOrTable(
                                                  expenses: vm.expenses,
                                                  isMobile: width < 600,
                                                  userRole: role,
                                                );
                                              },
                                            ),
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
          floatingActionButton: FloatingActionButton(
            backgroundColor: const Color(0xFF1152D4),
            onPressed: () {
              final provider = context.read<ExpenseProvider>();
              showDialog(
                context: context,
                builder: (_) => AddExpenseDialog(provider: provider),
              );
            },
            child: const Icon(Icons.add, color: Colors.white),
          ),
        );
      },
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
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
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(AppLocalizations.of(context)?.expenses ?? 'Expenses', style: Theme.of(context).textTheme.headlineSmall),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: vm.selectedFilter,
                icon: const Icon(Icons.calendar_today, size: 16),
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                onChanged: (String? newValue) async {
                  if (newValue != null) {
                    if (newValue == 'Custom') {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        vm.applyFilter('Custom', customStart: picked.start, customEnd: picked.end);
                      }
                    } else {
                      vm.applyFilter(newValue);
                    }
                  }
                },
                items: <String>['This Month', 'Today', 'This Week', 'This Year', 'All Time', 'Custom']
                    .map<DropdownMenuItem<String>>((String value) {
                  String localizedText = value;
                  switch (value) {
                    case 'This Month':
                      localizedText = AppLocalizations.of(context)?.thisMonth ?? 'This Month';
                      break;
                    case 'Today':
                      localizedText = AppLocalizations.of(context)?.today ?? 'Today';
                      break;
                    case 'This Week':
                      localizedText = AppLocalizations.of(context)?.thisWeek ?? 'This Week';
                      break;
                    case 'This Year':
                      localizedText = AppLocalizations.of(context)?.thisYear ?? 'This Year';
                      break;
                    case 'All Time':
                      localizedText = AppLocalizations.of(context)?.allTime ?? 'All Time';
                      break;
                    case 'Custom':
                      localizedText = AppLocalizations.of(context)?.custom ?? 'Custom';
                      break;
                  }
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Text(localizedText),
                    ),
                  );
                }).toList(),
              ),
            ),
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
          Text(AppLocalizations.of(context)?.totalExpense ?? 'Total Expense', style: Theme.of(context).textTheme.titleMedium),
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

/* ========================= LIST OR TABLE ========================= */

class _ExpenseListOrTable extends StatelessWidget {
  final List<DailyExpense> expenses;
  final bool isMobile;
  final String userRole;

  const _ExpenseListOrTable({
    required this.expenses,
    required this.isMobile,
    this.userRole = 'SUPER_ADMIN',
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (isMobile) {
      return ListView.separated(
        itemCount: expenses.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final e = expenses[index];
          return AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        e.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      'Rs ${CurrencyFormatter.format(e.amount)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                        fontSize: 16,
                      ),
                    ),
                    if (!(e.note?.startsWith('tx_charge:') ?? false) && userRole != 'SALESMAN')
                      PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 20),
                      padding: EdgeInsets.zero,
                      onSelected: (value) async {
                        final provider = context.read<ExpenseProvider>();
                        if (value == 'edit') {
                          showDialog(
                            context: context,
                            builder: (_) => AddExpenseDialog(
                              provider: provider,
                              expenseToEdit: e,
                            ),
                          );
                        } else if (value == 'delete') {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(AppLocalizations.of(context)?.deleteItem ?? 'Delete Item'),
                              content: Text(loc?.deleteExpenseConfirm ?? 'Are you sure you want to delete this expense?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc?.cancel ?? 'Cancel')),
                                TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(loc?.delete ?? 'Delete', style: const TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (confirm == true && e.id != null) {
                            provider.deleteExpense(e.id!);
                          }
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(value: 'edit', child: Row(children: [const Icon(Icons.edit, size: 18), const SizedBox(width: 8), Text(loc?.edit ?? 'Edit')])),
                        PopupMenuItem(value: 'delete', child: Row(children: [const Icon(Icons.delete, size: 18, color: Colors.red), const SizedBox(width: 8), Text(loc?.delete ?? 'Delete', style: const TextStyle(color: Colors.red))])),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        e.category,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatDate(e.expenseDate),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
                if (e.note != null && e.note!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    e.note!.startsWith('tx_charge:') ? 'Linked to Transaction' : e.note!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: AppPaginatedTable<DailyExpense>(
        columnSpacing: 24,
        headingRowColor: WidgetStateProperty.all(
          Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        items: expenses,
        columns: [
          const DataColumn(
            label: Text(
              '#',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          DataColumn(label: Text(AppLocalizations.of(context)?.dateCaps ?? 'DATE')),
          DataColumn(label: Text(AppLocalizations.of(context)?.titleCaps ?? 'TITLE')),
          DataColumn(label: Text(AppLocalizations.of(context)?.categoryCaps ?? 'CATEGORY')),
          DataColumn(label: Text(AppLocalizations.of(context)?.noteCaps ?? 'NOTE')),
          DataColumn(
            numeric: true,
            label: Align(
              alignment: Alignment.centerRight,
              child: Text(AppLocalizations.of(context)?.amountCaps ?? 'AMOUNT'),
            ),
          ),
          DataColumn(label: Text(AppLocalizations.of(context)?.actions ?? 'ACTIONS')),
        ],
        buildIndexedRow: (index, e) {
          return DataRow(
            cells: [
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ),
              DataCell(Text(_formatDate(e.expenseDate))),
              DataCell(
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(e.title, overflow: TextOverflow.ellipsis),
                ),
              ),
              DataCell(Text(e.category)),
              DataCell(
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(e.note != null && e.note!.startsWith('tx_charge:') ? (loc?.linkedToTransaction ?? 'Linked to Transaction') : (e.note ?? '-'), overflow: TextOverflow.ellipsis),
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
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!(e.note?.startsWith('tx_charge:') ?? false) && userRole != 'SALESMAN') ...[
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (_) => AddExpenseDialog(
                              provider: context.read<ExpenseProvider>(),
                              expenseToEdit: e,
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(AppLocalizations.of(context)?.deleteItem ?? 'Delete Item'),
                              content: Text(loc?.deleteExpenseConfirm ?? 'Are you sure you want to delete this expense?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc?.cancel ?? 'Cancel')),
                                TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(loc?.delete ?? 'Delete', style: const TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                          if (confirm == true && e.id != null) {
                            context.read<ExpenseProvider>().deleteExpense(e.id!);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.year}';
  }
}
