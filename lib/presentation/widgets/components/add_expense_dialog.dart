import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

import 'package:inventory_management_system/providers/expense_provider.dart';
import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:intl/intl.dart';

class AddExpenseDialog extends StatefulWidget {
  final ExpenseProvider provider;
  final DailyExpense? expenseToEdit;

  const AddExpenseDialog({super.key, required this.provider, this.expenseToEdit});

  @override
  State<AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<AddExpenseDialog> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  String _category = 'General';
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    if (widget.expenseToEdit != null) {
      final e = widget.expenseToEdit!;
      _titleCtrl.text = e.title;
      _amountCtrl.text = e.amount.toString();
      _noteCtrl.text = e.note ?? '';
      _category = e.category;
      _selectedDate = e.expenseDate;
    } else {
      _selectedDate = DateTime.now();
    }
  }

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
      title: Text(widget.expenseToEdit == null ? (AppLocalizations.of(context)?.addExpense ?? 'Add Expense') : (AppLocalizations.of(context)?.editExpense ?? 'Edit Expense')),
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
                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.title ?? 'Title'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? (AppLocalizations.of(context)?.requiredField ?? 'Required') : null,
              ),

              const SizedBox(height: 12),

              /// AMOUNT
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.amount ?? 'Amount'),
                validator: (v) {
                  final value = double.tryParse(v ?? '');
                  if (value == null || value <= 0) {
                    return AppLocalizations.of(context)?.enterValidAmount ?? 'Enter valid amount';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

              /// CATEGORY
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.category ?? 'Category'),
                items: [
                  DropdownMenuItem(value: 'General', child: Text(AppLocalizations.of(context)?.general ?? 'General')),
                  DropdownMenuItem(value: 'Fuel', child: Text(AppLocalizations.of(context)?.fuel ?? 'Fuel')),
                  DropdownMenuItem(value: 'Salary', child: Text(AppLocalizations.of(context)?.salary ?? 'Salary')),
                  DropdownMenuItem(
                    value: 'Utilities',
                    child: Text(AppLocalizations.of(context)?.utilities ?? 'Utilities'),
                  ),
                  DropdownMenuItem(value: 'Office', child: Text(AppLocalizations.of(context)?.office ?? 'Office')),
                ],
                onChanged: (v) => _category = v!,
              ),

              const SizedBox(height: 12),

              /// DATE PICKER
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setState(() {
                      _selectedDate = picked;
                    });
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)?.date ?? 'Date',
                    border: const OutlineInputBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                      const Icon(Icons.calendar_today, size: 20),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              /// NOTE (✅ NOW SAVED)
              TextFormField(
                controller: _noteCtrl,
                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.noteOptional ?? 'Note (optional)'),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
        ),
        ElevatedButton(onPressed: _saveExpense, child: Text(AppLocalizations.of(context)?.save ?? 'Save')),
      ],
    );
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;

    final businessId = await UserDao.getActiveBusinessId();

    if (!mounted) return;

    final expenseData = DailyExpense(
      id: widget.expenseToEdit?.id,
      businessId: businessId,
      title: _titleCtrl.text.trim(),
      category: _category,
      amount: double.parse(_amountCtrl.text),
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      expenseDate: _selectedDate,
      createdAt: widget.expenseToEdit?.createdAt ?? DateTime.now(),
    );

    if (widget.expenseToEdit == null) {
      widget.provider.addExpense(expenseData);
    } else {
      widget.provider.updateExpense(expenseData);
    }

    Navigator.of(context).pop();
  }
}
