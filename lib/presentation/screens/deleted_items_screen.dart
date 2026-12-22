import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_password_dialog.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:intl/intl.dart';

class DeletedItemsScreen extends StatefulWidget {
  const DeletedItemsScreen({super.key});

  @override
  State<DeletedItemsScreen> createState() => _DeletedItemsScreenState();
}

class _DeletedItemsScreenState extends State<DeletedItemsScreen> {
  bool loading = true;
  List<Map<String, dynamic>> deletedBills = [];
  List<Map<String, dynamic>> deletedPayments = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => loading = true);
    try {
      final bills = await TransactionDao.fetchDeletedTransactions();
      final payments = await TransactionDao.fetchDeletedCashEntries();
      if (mounted) {
        setState(() {
          deletedBills = bills;
          deletedPayments = payments;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  String formatDateTime(String? isoString) {
    if (isoString == null) return '-';
    try {
      final dateTime = DateTime.parse(isoString);
      final date = DateFormat('dd MMM yyyy').format(dateTime);
      final time = DateFormat('hh:mm a').format(dateTime);
      return '$date | $time';
    } catch (e) {
      return isoString;
    }
  }

  Future<void> _restoreBill(int transactionId) async {
    final ok = await AppPasswordDialog.confirm(context);
    if (!ok) return;

    setState(() => loading = true);
    try {
      await TransactionService.restoreTransaction(transactionId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction restored successfully'), backgroundColor: Colors.green),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _restorePayment(int cashEntryId) async {
    final ok = await AppPasswordDialog.confirm(context);
    if (!ok) return;

    setState(() => loading = true);
    try {
      await TransactionService.restoreCashEntry(cashEntryId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment restored successfully'), backgroundColor: Colors.green),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildBillsTab() {
    if (deletedBills.isEmpty) {
      return const Center(child: Text('No deleted bills found'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: deletedBills.length,
      itemBuilder: (context, index) {
        final bill = deletedBills[index];
        final type = bill['type'] as String;
        final isSale = type == 'sale';
        final total = (bill['total'] as num).toDouble();
        final partyName = bill['party_name'] ?? 'Unknown';
        final items = bill['product_names'] ?? '-';

        return AppCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSale ? 'Sale Bill ${bill['bill_no'] ?? ''}' : 'Purchase Bill ${bill['bill_no'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      'Rs ${total.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isSale ? Colors.green : Colors.red,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Party: $partyName', style: const TextStyle(color: Colors.black87)),
                Text('Items: $items', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                Text('Date: ${formatDateTime(bill['created_at'])}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                const Divider(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.restore, size: 18),
                    label: const Text('Restore Bill'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: () => _restoreBill(bill['id'] as int),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentsTab() {
    if (deletedPayments.isEmpty) {
      return const Center(child: Text('No deleted payments found'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: deletedPayments.length,
      itemBuilder: (context, index) {
        final payment = deletedPayments[index];
        final isIn = payment['type'] == 'in';
        final amount = (payment['amount'] as num).toDouble();
        final partyName = payment['party_name'] ?? 'Unknown Party';
        final paymentType = payment['payment_type'] ?? 'cash';

        return AppCard(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isIn ? 'Payment Received' : 'Payment Sent',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      'Rs ${amount.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isIn ? Colors.green : Colors.red,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Party: $partyName', style: const TextStyle(color: Colors.black87)),
                Text('Method: ${paymentType.toString().toUpperCase()}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                if (payment['bank_name'] != null)
                   Text('Bank: ${payment['bank_name']} | Acc: ${payment['account'] ?? '-'}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                if (payment['bill_no'] != null)
                   Text('Linked Bill: ${payment['bill_no']}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                Text('Date: ${formatDateTime(payment['created_at'])}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                const Divider(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.restore, size: 18),
                    label: const Text('Restore Payment'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: () => _restorePayment(payment['id'] as int),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Recycle Bin', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1152D4),
          elevation: 1,
          bottom: const TabBar(
            labelColor: Color(0xFF1152D4),
            unselectedLabelColor: Colors.black54,
            indicatorColor: Color(0xFF1152D4),
            tabs: [
              Tab(text: 'Deleted Bills'),
              Tab(text: 'Deleted Payments'),
            ],
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildBillsTab(),
                  _buildPaymentsTab(),
                ],
              ),
      ),
    );
  }
}
