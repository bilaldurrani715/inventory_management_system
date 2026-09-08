import 'package:inventory_management_system/data/daos/expense_dao.dart';
import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class ExpenseProvider extends ChangeNotifier {
  final ExpenseDao dao;

  ExpenseProvider(this.dao) {
    CloudSyncService().syncFinishedTrigger.addListener(load);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(load);
    super.dispose();
  }

  DateTime selectedDate = DateTime.now();
  DateTime? startDate;
  DateTime? endDate;
  String selectedFilter = 'This Month';
  
  List<DailyExpense> expenses = [];
  double total = 0;
  bool loading = false;

  Future<void> load() async {
    loading = true;
    notifyListeners();

    final businessId = await UserDao.getActiveBusinessId();
    
    // Default to current month if not explicitly set
    if (startDate == null && endDate == null && selectedFilter == 'This Month') {
       startDate = DateTime(selectedDate.year, selectedDate.month, 1);
       endDate = selectedDate;
    }

    expenses = await dao.fetchByDateRange(startDate, endDate, businessId);
    total = await dao.totalExpenseByDateRange(startDate, endDate, businessId);

    loading = false;
    notifyListeners();
  }

  Future<void> addExpense(DailyExpense expense) async {
    await dao.addExpenseWithCashCut(expense);
    await load();
  }

  Future<void> updateExpense(DailyExpense expense) async {
    await dao.updateExpenseWithCashCut(expense);
    await load();
  }

  Future<void> deleteExpense(int id) async {
    await dao.deleteExpense(id);
    await load();
  }

  void changeDate(DateTime date) {
    selectedDate = date;
    startDate = DateTime(date.year, date.month, date.day);
    endDate = startDate;
    selectedFilter = 'Custom';
    load();
  }
  
  void applyFilter(String filter, {DateTime? customStart, DateTime? customEnd}) {
    selectedFilter = filter;
    final now = DateTime.now();
    if (filter == 'Today') {
      startDate = DateTime(now.year, now.month, now.day);
      endDate = startDate;
    } else if (filter == 'This Week') {
      startDate = now.subtract(Duration(days: now.weekday - 1));
      endDate = now;
    } else if (filter == 'This Month') {
      startDate = DateTime(now.year, now.month, 1);
      endDate = now;
    } else if (filter == 'This Year') {
      startDate = DateTime(now.year, 1, 1);
      endDate = now;
    } else if (filter == 'All Time') {
      startDate = null;
      endDate = null;
    } else if (filter == 'Custom') {
      startDate = customStart;
      endDate = customEnd;
    }
    load();
  }
}
