import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/screens/bank/bank_transaction_history_screen.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

const double kTabletWidth = 900;

class BankAccountsScreen extends StatefulWidget {
  const BankAccountsScreen({Key? key}) : super(key: key);

  @override
  _BankAccountsScreenState createState() => _BankAccountsScreenState();
}

class _BankAccountsScreenState extends State<BankAccountsScreen> {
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
                    decoration: const InputDecoration(labelText: 'Bank Name'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _accountTitleController,
                    decoration: const InputDecoration(labelText: 'Account Title'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _accountNumberController,
                    decoration: const InputDecoration(labelText: 'Account Number'),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  if (accountToEdit == null) // Only allow initial balance on creation
                    TextFormField(
                      controller: _balanceController,
                      decoration: const InputDecoration(labelText: 'Initial Balance'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) {
                        if (v!.isEmpty) return 'Required';
                        if (double.tryParse(v) == null) return 'Invalid number';
                        return null;
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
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
              child: const Text('Save'),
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
                  title: const Text('Bank Accounts', style: TextStyle(fontWeight: FontWeight.bold)),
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
                        Text(
                          'Bank Accounts',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : _accounts.isEmpty
                                ? const Center(child: Text('No bank accounts found.'))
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
                                          trailing: Text(
                                            'Rs. ${acc['balance']}',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
            tooltip: 'Add Bank Account',
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}
