import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/cash_book_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class AccountTransferDialog extends StatefulWidget {
  final VoidCallback onSaved;

  const AccountTransferDialog({
    super.key,
    required this.onSaved,
  });

  static Future<void> show(BuildContext context, {required VoidCallback onSaved}) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 650;

    if (isDesktop) {
      return showDialog(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: AccountTransferDialog(onSaved: onSaved),
          ),
        ),
      );
    } else {
      return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: AccountTransferDialog(onSaved: onSaved),
          ),
        ),
      );
    }
  }

  @override
  State<AccountTransferDialog> createState() => _AccountTransferDialogState();
}

class _AccountTransferDialogState extends State<AccountTransferDialog> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _transferType = 'cash_to_bank'; // 'cash_to_bank' | 'bank_to_cash' | 'bank_to_bank'
  DateTime _selectedDate = DateTime.now();

  double _cashInHand = 0.0;
  List<Map<String, dynamic>> _bankAccounts = [];
  int? _fromBankId;
  int? _toBankId;

  int _businessId = 1;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final bId = await UserDao.getActiveBusinessId();
    _businessId = bId;

    final summary = await CashBookDao.getSummary(businessId: _businessId);
    final banks = await BankAccountDao.getAllAccounts(_businessId);

    if (!mounted) return;
    setState(() {
      _cashInHand = (summary['cash_in_hand'] as num?)?.toDouble() ?? 0.0;
      _bankAccounts = banks;

      if (_bankAccounts.isNotEmpty) {
        _toBankId = _bankAccounts.first['id'] as int;
        if (_bankAccounts.length > 1) {
          _fromBankId = _bankAccounts.first['id'] as int;
          _toBankId = _bankAccounts[1]['id'] as int;
        } else {
          _fromBankId = _bankAccounts.first['id'] as int;
        }
      }

      _isLoading = false;
    });
  }

  Map<String, dynamic>? get _fromBank {
    return _bankAccounts.firstWhere(
      (b) => b['id'] == _fromBankId,
      orElse: () => <String, dynamic>{},
    );
  }

  Map<String, dynamic>? get _toBank {
    return _bankAccounts.firstWhere(
      (b) => b['id'] == _toBankId,
      orElse: () => <String, dynamic>{},
    );
  }

  double get _sourceAvailableBalance {
    if (_transferType == 'cash_to_bank') {
      return _cashInHand;
    } else {
      return (_fromBank?['balance'] as num?)?.toDouble() ?? 0.0;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final double amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.amountGreaterThanZero ?? 'Please enter an amount greater than zero')),
      );
      return;
    }

    if (_transferType == 'cash_to_bank' && _toBankId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.selectDestinationBankAccount ?? 'Please select a destination bank account')),
      );
      return;
    }

    if (_transferType == 'bank_to_cash' && _fromBankId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.selectSourceBankAccount ?? 'Please select a source bank account')),
      );
      return;
    }

    if (_transferType == 'bank_to_bank') {
      if (_fromBankId == null || _toBankId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc?.selectBothSourceAndDestinationBankAccounts ?? 'Please select both source and destination bank accounts')),
        );
        return;
      }
      if (_fromBankId == _toBankId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc?.sourceAndDestinationCannotBeSame ?? 'Source and destination bank accounts cannot be the same')),
        );
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final note = _noteCtrl.text.trim();

      await CashBookDao.recordTransfer(
        businessId: _businessId,
        transferType: _transferType,
        amount: amount,
        fromBankAccountId: _fromBankId,
        toBankAccountId: _toBankId,
        note: note.isNotEmpty ? note : null,
        date: _selectedDate,
      );

      CloudSyncService().triggerAutoSync();

      if (!mounted) return;
      Navigator.pop(context);
      widget.onSaved();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF4F46E5),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            'Successfully transferred Rs ${CurrencyFormatter.format(amount)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade600,
          content: Text('Transfer Error: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 280,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // HEADER
            _buildHeader(),

            const SizedBox(height: 18),

            // AMOUNT FIELD
            _buildAmountField(),

            const SizedBox(height: 18),

            // TRANSFER TYPE TABS
            _buildTypeSelector(),

            const SizedBox(height: 16),

            // SOURCE & DESTINATION CARDS
            _buildVisualFlowCards(),

            const SizedBox(height: 16),

            // ACCOUNT DROPDOWNS
            _buildDropdowns(),

            const SizedBox(height: 16),

            // DATE & NOTE
            _buildDateAndNote(),

            const SizedBox(height: 24),

            // SUBMIT BUTTON
            _buildSubmitButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.swap_horiz_rounded,
                color: Color(0xFF4F46E5),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc?.accountTransfer ?? 'Account Transfer',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  loc?.transferFundsBetweenCashAndBank ?? 'Transfer funds between Cash and Bank Accounts',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
          splashRadius: 20,
        ),
      ],
    );
  }

  Widget _buildAmountField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc?.transferAmountUpper ?? 'TRANSFER AMOUNT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: Color(0xFF64748B),
                ),
              ),
              Text(
                '${loc?.available ?? "Available"}: Rs ${CurrencyFormatter.format(_sourceAvailableBalance)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _sourceAvailableBalance > 0 ? const Color(0xFF0D9488) : Colors.red.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Rs',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                  decoration: const InputDecoration(
                    hintText: '0.00',
                    hintStyle: TextStyle(color: Color(0xFFCBD5E1)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return loc?.pleaseEnterAmount ?? 'Please enter amount';
                    final num? val = num.tryParse(v.trim());
                    if (val == null || val <= 0) return loc?.invalidAmount ?? 'Invalid amount';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _typeChip(
            id: 'cash_to_bank',
            label: 'Cash ➔ Bank',
            icon: Icons.payments_rounded,
          ),
          const SizedBox(width: 8),
          _typeChip(
            id: 'bank_to_cash',
            label: 'Bank ➔ Cash',
            icon: Icons.account_balance_wallet_rounded,
          ),
          const SizedBox(width: 8),
          _typeChip(
            id: 'bank_to_bank',
            label: 'Bank ➔ Bank',
            icon: Icons.account_balance_rounded,
          ),
        ],
      ),
    );
  }

  Widget _typeChip({required String id, required String label, required IconData icon}) {
    final isSelected = _transferType == id;
    return ChoiceChip(
      showCheckmark: false,
      avatar: Icon(
        icon,
        size: 16,
        color: isSelected ? Colors.white : Colors.grey.shade700,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? Colors.white : const Color(0xFF1E293B),
          fontSize: 13,
        ),
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF4F46E5),
      backgroundColor: const Color(0xFFF1F5F9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(
        color: isSelected ? const Color(0xFF4F46E5) : Colors.grey.shade200,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _transferType = id;
          });
        }
      },
    );
  }

  Widget _buildVisualFlowCards() {
    String fromName = loc?.cashInHand ?? 'Cash in Hand';
    String toName = _toBank?['bank_name'] ?? (loc?.bankAccount ?? 'Bank Account');
    double fromBal = _cashInHand;
    double toBal = (_toBank?['balance'] as num?)?.toDouble() ?? 0.0;

    if (_transferType == 'bank_to_cash') {
      fromName = _fromBank?['bank_name'] ?? (loc?.bankAccount ?? 'Bank Account');
      toName = loc?.cashInHand ?? 'Cash in Hand';
      fromBal = (_fromBank?['balance'] as num?)?.toDouble() ?? 0.0;
      toBal = _cashInHand;
    } else if (_transferType == 'bank_to_bank') {
      fromName = _fromBank?['bank_name'] ?? (loc?.sourceBank ?? 'Source Bank');
      toName = _toBank?['bank_name'] ?? (loc?.targetBank ?? 'Target Bank');
      fromBal = (_fromBank?['balance'] as num?)?.toDouble() ?? 0.0;
      toBal = (_toBank?['balance'] as num?)?.toDouble() ?? 0.0;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // FROM
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context)?.fromLabel ?? 'FROM', style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(
                    fromName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Rs ${CurrencyFormatter.format(fromBal)}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF0D9488), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),

          // ARROW
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Color(0xFF4F46E5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
            ),
          ),

          // TO
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TO', style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(
                    toName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Rs ${CurrencyFormatter.format(toBal)}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF4F46E5), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdowns() {
    if (_bankAccounts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Text(loc?.noBankAccountsFoundAddFirst ?? 'No bank accounts found. Please add bank accounts first in Bank Accounts screen.', style: const TextStyle(fontSize: 12)),
      );
    }

    if (_transferType == 'cash_to_bank') {
      return DropdownButtonFormField<int>(
        value: _toBankId != null && _bankAccounts.any((b) => b['id'] == _toBankId)
            ? _toBankId
            : _bankAccounts.first['id'] as int,
        decoration: InputDecoration(
          labelText: loc?.depositToBankAccount ?? 'Deposit To Bank Account',
          prefixIcon: const Icon(Icons.account_balance, size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        items: _bankAccounts.map((b) {
          final bName = b['bank_name'] ?? 'Bank';
          final title = b['account_title'] ?? '';
          final accNo = b['account_number'] ?? '';
          final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
          return DropdownMenuItem<int>(
            value: b['id'] as int,
            child: Text(
              '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
              overflow: TextOverflow.ellipsis,
            ),
          );
        }).toList(),
        onChanged: (v) => setState(() => _toBankId = v),
      );
    } else if (_transferType == 'bank_to_cash') {
      return DropdownButtonFormField<int>(
        value: _fromBankId != null && _bankAccounts.any((b) => b['id'] == _fromBankId)
            ? _fromBankId
            : _bankAccounts.first['id'] as int,
        decoration: InputDecoration(
          labelText: loc?.withdrawFromBankAccount ?? 'Withdraw From Bank Account',
          prefixIcon: const Icon(Icons.account_balance, size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        items: _bankAccounts.map((b) {
          final bName = b['bank_name'] ?? 'Bank';
          final title = b['account_title'] ?? '';
          final accNo = b['account_number'] ?? '';
          final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
          return DropdownMenuItem<int>(
            value: b['id'] as int,
            child: Text(
              '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
              overflow: TextOverflow.ellipsis,
            ),
          );
        }).toList(),
        onChanged: (v) => setState(() => _fromBankId = v),
      );
    } else {
      // bank_to_bank
      return Column(
        children: [
          DropdownButtonFormField<int>(
            value: _fromBankId != null && _bankAccounts.any((b) => b['id'] == _fromBankId)
                ? _fromBankId
                : _bankAccounts.first['id'] as int,
            decoration: InputDecoration(
              labelText: loc?.fromBankAccount ?? 'From Bank Account',
              prefixIcon: const Icon(Icons.account_balance, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            items: _bankAccounts.map((b) {
              final bName = b['bank_name'] ?? 'Bank';
              final title = b['account_title'] ?? '';
              final accNo = b['account_number'] ?? '';
              final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
              return DropdownMenuItem<int>(
                value: b['id'] as int,
                child: Text(
                  '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (v) => setState(() => _fromBankId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: _toBankId != null && _bankAccounts.any((b) => b['id'] == _toBankId)
                ? _toBankId
                : (_bankAccounts.length > 1 ? _bankAccounts[1]['id'] as int : _bankAccounts.first['id'] as int),
            decoration: InputDecoration(
              labelText: loc?.toBankAccount ?? 'To Bank Account',
              prefixIcon: const Icon(Icons.account_balance, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            items: _bankAccounts.map((b) {
              final bName = b['bank_name'] ?? 'Bank';
              final title = b['account_title'] ?? '';
              final accNo = b['account_number'] ?? '';
              final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
              return DropdownMenuItem<int>(
                value: b['id'] as int,
                child: Text(
                  '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (v) => setState(() => _toBankId = v),
          ),
        ],
      );
    }
  }

  Widget _buildDateAndNote() {
    return Row(
      children: [
        // Date
        Expanded(
          flex: 4,
          child: InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setState(() => _selectedDate = picked);
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF64748B)),
                  const SizedBox(width: 8),
                  Text(
                    '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Note
        Expanded(
          flex: 6,
          child: TextFormField(
            controller: _noteCtrl,
            decoration: InputDecoration(
              hintText: loc?.noteRefOptional ?? 'Note / Ref (Optional)',
              prefixIcon: const Icon(Icons.notes_rounded, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      onPressed: _isSaving ? null : _submit,
      icon: _isSaving
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.swap_horiz_rounded, size: 20),
      label: Text(
        _isSaving ? (loc?.processingTransfer ?? 'Processing Transfer...') : (loc?.completeTransfer ?? 'Complete Transfer'),
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    );
  }
}
