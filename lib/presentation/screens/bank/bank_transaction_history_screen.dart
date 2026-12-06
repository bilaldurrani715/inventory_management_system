import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/bank_transaction_dao.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class BankTransactionHistoryScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> account;

  const BankTransactionHistoryScreen({
    Key? key,
    required this.businessId,
    required this.account,
  }) : super(key: key);

  @override
  _BankTransactionHistoryScreenState createState() =>
      _BankTransactionHistoryScreenState();
}

class _BankTransactionHistoryScreenState
    extends State<BankTransactionHistoryScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
    CloudSyncService().syncFinishedTrigger.addListener(_loadTransactions);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadTransactions);
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    setState(() => _isLoading = true);
    final data = await BankTransactionDao.getTransactionsByAccount(
      widget.account['id'],
    );
    setState(() {
      _transactions = data;
      _isLoading = false;
    });
  }

  Future<void> _showTransactionDialog(String type) async {
    final _formKey = GlobalKey<FormState>();
    final _amountController = TextEditingController();
    final _descController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${loc?.add ?? "Add"} $type'),
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _amountController,
                  decoration: InputDecoration(
                    labelText: loc?.amountRs ?? 'Amount (Rs)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty)
                      return loc?.requiredField ?? 'Required';
                    final val = double.tryParse(v);
                    if (val == null || val <= 0)
                      return loc?.invalidAmount ?? 'Enter a valid amount';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descController,
                  decoration: InputDecoration(
                    labelText:
                        loc?.descriptionOptional ?? 'Description (Optional)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (_formKey.currentState!.validate()) {
                  await BankTransactionDao.addTransaction(
                    businessId: widget.businessId,
                    accountId: widget.account['id'],
                    type: type,
                    amount: double.parse(_amountController.text.trim()),
                    date: DateTime.now().toIso8601String(),
                    description: _descController.text.trim(),
                  );
                  Navigator.pop(context);
                  _loadTransactions();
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
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.account['bank_name']} Transactions'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _transactions.isEmpty
          ? Center(
              child: Text(
                AppLocalizations.of(context)?.noTransactionsYet ??
                    'No transactions yet.',
              ),
            )
          : ListView.builder(
              itemCount: _transactions.length,
              itemBuilder: (context, index) {
                final tx = _transactions[index];
                final isDeposit = tx['type'] == 'DEPOSIT';
                final dateStr = tx['transaction_date'] ?? '';
                String formattedDate = '';
                if (dateStr.isNotEmpty) {
                  try {
                    formattedDate = DateFormat(
                      'dd MMM yyyy, hh:mm a',
                    ).format(DateTime.parse(dateStr));
                  } catch (_) {
                    formattedDate = dateStr;
                  }
                }

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: ListTile(
                    leading: Icon(
                      isDeposit ? Icons.arrow_downward : Icons.arrow_upward,
                      color: isDeposit ? Colors.green : Colors.red,
                    ),
                    title: Text(tx['type']),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formattedDate),
                        if (tx['description'] != null &&
                            tx['description'].toString().isNotEmpty)
                          Text('Note: ${tx['description']}'),
                      ],
                    ),
                    trailing: Text(
                      'Rs. ${tx['amount']}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: isDeposit ? Colors.green : Colors.red,
                      ),
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showTransactionDialog('WITHDRAWAL'),
                  icon: const Icon(Icons.remove_circle_outline),
                  label: Text(loc?.withdrawal ?? 'Withdrawal'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade100,
                    foregroundColor: Colors.red.shade900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showTransactionDialog('DEPOSIT'),
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text(loc?.deposit ?? 'Deposit'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade100,
                    foregroundColor: Colors.green.shade900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
