import 'package:flutter/material.dart';

import 'package:inventory_management_system/providers/expense_provider.dart';
import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

class AddExpenseDialog extends StatefulWidget {
  final ExpenseProvider provider;

  const AddExpenseDialog({super.key, required this.provider});

  @override
  State<AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<AddExpenseDialog> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  String _category = 'General';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Expense'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              /// TITLE
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),

              const SizedBox(height: 12),

              /// AMOUNT
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount'),
                validator: (v) {
                  final value = double.tryParse(v ?? '');
                  if (value == null || value <= 0) {
                    return 'Enter valid amount';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

              /// CATEGORY
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'General', child: Text('General')),
                  DropdownMenuItem(value: 'Fuel', child: Text('Fuel')),
                  DropdownMenuItem(value: 'Salary', child: Text('Salary')),
                  DropdownMenuItem(
                    value: 'Utilities',
                    child: Text('Utilities'),
                  ),
                  DropdownMenuItem(value: 'Office', child: Text('Office')),
                ],
                onChanged: (v) => _category = v!,
              ),

              const SizedBox(height: 12),

              /// NOTE (✅ NOW SAVED)
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _saveExpense, child: const Text('Save')),
      ],
    );
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;

    final businessId = await UserDao.getActiveBusinessId();

    if (!mounted) return;

    widget.provider.addExpense(
      DailyExpense(
        businessId: businessId,
        title: _titleCtrl.text.trim(),
        category: _category,
        amount: double.parse(_amountCtrl.text),
        note: _noteCtrl.text.trim().isEmpty
            ? null
            : _noteCtrl.text.trim(), // ✅ FIX
        expenseDate: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    );

    Navigator.of(context).pop();
  }
}
