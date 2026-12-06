import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/screens/bank/bank_transaction_history_screen.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

import 'package:inventory_management_system/presentation/screens/Cash Book/widgets/account_transfer_dialog.dart';

import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';

import '../../../l10n/app_localizations.dart';

const double kTabletWidth = 900;

class BankAccountsScreen extends StatefulWidget {
  const BankAccountsScreen({Key? key}) : super(key: key);

  @override
  _BankAccountsScreenState createState() => _BankAccountsScreenState();
}

class _BankAccountsScreenState extends State<BankAccountsScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  List<Map<String, dynamic>> _accounts = [];
  bool _isLoading = true;
  int _businessId = 1;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
    CloudSyncService().syncFinishedTrigger.addListener(_loadAccounts);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadAccounts);
    super.dispose();
  }


  Future<void> _loadAccounts() async {
    setState(() => _isLoading = true);
    final bid = await UserDao.getActiveBusinessId();
    if (bid != null) {
      _businessId = bid;
    }
    final data = await BankAccountDao.getAllAccounts(_businessId);
    setState(() {
      _accounts = data;
      _isLoading = false;
    });
  }

  Future<bool> _confirmActionWithPin({required String actionLabel}) async {
    final hasPassword = await UserDao.hasPassword();
    if (!hasPassword) return true;

    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('${loc?.confirm ?? "Confirm"} $actionLabel'),
        content: AppTextField(
          controller: pinCtrl,
          label: 'Enter PIN',
          obscureText: true,
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final valid = await UserDao.login(pinCtrl.text.trim());
              if (!ctx.mounted) return;
              if (valid) {
                Navigator.pop(ctx, true);
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(loc?.invalidPinTryAgain ?? 'Invalid PIN. Please try again.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
    return ok ?? false;
  }

  Future<void> _handleDeleteAccount(Map<String, dynamic> acc) async {
    final double balance = (acc['balance'] is num)
        ? (acc['balance'] as num).toDouble()
        : double.tryParse(acc['balance']?.toString() ?? '0') ?? 0.0;

    // 1. Balance must be zero to delete
    if (balance.abs() > 0.001) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 8),
              Text(loc?.cannotDeleteAccount ?? 'Cannot Delete Account'),
            ],
          ),
          content: Text(
            'This bank account currently has a remaining balance of Rs. ${acc['balance']}.\n\n'
            'Please transfer all funds to another bank account or Cash in Hand before deleting.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: Text(loc?.transferFunds ?? 'Transfer Funds'),
              onPressed: () {
                Navigator.pop(ctx);
                AccountTransferDialog.show(context, onSaved: _loadAccounts);
              },
            ),
          ],
        ),
      );
      return;
    }

    // 2. Confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc?.deleteBankAccount ?? 'Delete Bank Account'),
        content: Text(
          '${loc?.deleteBankAccountConfirm ?? "Do you want to delete the account"} "${acc['bank_name']} - ${acc['account_title']}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc?.no ?? 'No'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(loc?.yesDelete ?? 'Yes, Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // 3. Ask for Secure PIN
    if (!mounted) return;
    final pinAllowed = await _confirmActionWithPin(actionLabel: 'Delete Account');
    if (!pinAllowed) return;

    // 4. Delete account
    final int accId = (acc['id'] as num).toInt();
    await BankAccountDao.deleteAccount(accId);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Account "${acc['bank_name']}" deleted successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    }
    _loadAccounts();
  }

  Future<void> _showAddAccountDialog([Map<String, dynamic>? accountToEdit]) async {
    final _formKey = GlobalKey<FormState>();
    final _bankNameController = TextEditingController(text: accountToEdit?['bank_name'] ?? '');
    final _accountTitleController = TextEditingController(text: accountToEdit?['account_title'] ?? '');
    final _accountNumberController = TextEditingController(text: accountToEdit?['account_number'] ?? '');
    final _balanceController = TextEditingController(text: accountToEdit?['balance']?.toString() ?? '0');

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(accountToEdit == null ? 'Add Bank Account' : 'Edit Bank Account'),
          content: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _bankNameController,
                    decoration: InputDecoration(labelText: loc?.bankName ?? 'Bank Name'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _accountTitleController,
                    decoration: InputDecoration(labelText: loc?.accountTitle ?? 'Account Title'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _accountNumberController,
                    decoration: InputDecoration(labelText: loc?.accountNumber ?? 'Account Number'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  if (accountToEdit == null) // Only allow initial balance on creation
                    TextFormField(
                      controller: _balanceController,
                      decoration: InputDecoration(labelText: loc?.initialBalance ?? 'Initial Balance'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) {
                        if (v!.isEmpty) return 'Required';
                        if (double.tryParse(v) == null) return loc?.invalidAmount ?? 'Invalid number';
                        return null;
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            if (accountToEdit != null)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(loc?.delete ?? 'Delete'),
                onPressed: () {
                  Navigator.pop(context);
                  _handleDeleteAccount(accountToEdit);
                },
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_formKey.currentState!.validate()) {
                  if (accountToEdit == null) {
                    await BankAccountDao.createAccount(
                      businessId: _businessId,
                      bankName: _bankNameController.text.trim(),
                      accountTitle: _accountTitleController.text.trim(),
                      accountNumber: _accountNumberController.text.trim(),
                      initialBalance: double.parse(_balanceController.text.trim()),
                    );
                  } else {
                    await BankAccountDao.updateAccount(
                      accountToEdit['id'],
                      bankName: _bankNameController.text.trim(),
                      accountTitle: _accountTitleController.text.trim(),
                      accountNumber: _accountNumberController.text.trim(),
                    );
                  }
                  Navigator.pop(context);
                  _loadAccounts();
                }
              },
              child: Text(loc?.save ?? 'Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(loc?.bankAccounts ?? 'Bank Accounts', style: const TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.bankAccounts),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.bankAccounts),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showSidebar) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              loc?.bankAccounts ?? 'Bank Accounts',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF4F46E5),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () => AccountTransferDialog.show(context, onSaved: _loadAccounts),
                                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                                  label: Text(loc?.transferFunds ?? 'Transfer Funds', style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF10B981),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () => _showAddAccountDialog(),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: Text(loc?.addAccount ?? 'Add Account', style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : _accounts.isEmpty
                                ? Center(child: Text(loc?.noBankAccountsFound ?? 'No bank accounts found.'))
                                : ListView.builder(
                                    itemCount: _accounts.length,
                                    itemBuilder: (context, index) {
                                      final acc = _accounts[index];
                                      return Card(
                                        margin: const EdgeInsets.symmetric(vertical: 5),
                                        child: ListTile(
                                          leading: const CircleAvatar(
                                            child: Icon(Icons.account_balance),
                                          ),
                                          title: Text('${acc['bank_name']} - ${acc['account_title']}'),
                                          subtitle: Text('A/C: ${acc['account_number']}'),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Rs. ${acc['balance']}',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                              ),
                                              const SizedBox(width: 8),
                                              IconButton(
                                                icon: const Icon(Icons.edit_outlined, size: 20, color: Colors.blueGrey),
                                                tooltip: 'Edit Account',
                                                onPressed: () => _showAddAccountDialog(acc),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                                                tooltip: 'Delete Account',
                                                onPressed: () => _handleDeleteAccount(acc),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => BankTransactionHistoryScreen(
                                                  businessId: _businessId,
                                                  account: acc,
                                                ),
                                              ),
                                            ).then((_) => _loadAccounts()); // reload balance on pop
                                          },
                                          onLongPress: () {
                                            _showAddAccountDialog(acc);
                                          },
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _showAddAccountDialog(),
            tooltip: loc?.addBankAccount ?? 'Add Bank Account',
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}
