import 'package:inventory_management_system/data/daos/expense_dao.dart';
import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:flutter/material.dart';

class ExpenseProvider extends ChangeNotifier {
  final ExpenseDao dao;

  ExpenseProvider(this.dao);

  DateTime selectedDate = DateTime.now();
  List<DailyExpense> expenses = [];
  double total = 0;
  bool loading = false;

  Future<void> load() async {
    loading = true;
    notifyListeners();

    expenses = await dao.fetchByDate(selectedDate);
    total = await dao.totalExpenseByDate(selectedDate);

    loading = false;
    notifyListeners();
  }

  Future<void> addExpense(DailyExpense expense) async {
    await dao.addExpenseWithCashCut(expense);
    await load();
  }

  void changeDate(DateTime date) {
    selectedDate = date;
    load();
  }
}
