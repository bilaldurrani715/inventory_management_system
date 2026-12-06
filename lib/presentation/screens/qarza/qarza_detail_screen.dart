import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/qarza_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/services/qarza_pdf_service.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class QarzaDetailScreen extends StatefulWidget {
  final int personId;
  final String personName;

  const QarzaDetailScreen({
    super.key,
    required this.personId,
    required this.personName,
  });

  @override
  State<QarzaDetailScreen> createState() => _QarzaDetailScreenState();
}

class _QarzaDetailScreenState extends State<QarzaDetailScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  bool _isLoading = true;
  int? _businessId;
  Map<String, dynamic>? _person;
  List<Map<String, dynamic>> _transactions = [];
  Map<String, double> _summary = {
    'total_given': 0.0,
    'total_given_return': 0.0,
    'net_given': 0.0,
    'total_taken': 0.0,
    'total_taken_return': 0.0,
    'net_taken': 0.0,
  };

  DateTime? _startDate;
  DateTime? _endDate;

  final _currencyFmt = NumberFormat('#,##0.00', 'en_US');
  final _dateFmt = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    _loadData();
    CloudSyncService().syncFinishedTrigger.addListener(_loadData);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadData);
    super.dispose();
  }


  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    _businessId = await UserDao.getActiveBusinessId();
    _person = await QarzaDao.getPersonById(widget.personId);
    if (_person != null) {
      _summary = await QarzaDao.getPersonSummary(widget.personId);
      _transactions = await QarzaDao.getTransactions(
        widget.personId,
        startDate: _startDate,
        endDate: _endDate,
      );
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _showAddTransactionDialog(String type) async {
    if (_businessId == null) return;

    final bankAccounts = await BankAccountDao.getAllAccounts(_businessId!);

    if (!mounted) return;

    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final bankNameCtrl = TextEditingController();
    final accNoCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    DateTime date = DateTime.now();
    String paymentType = 'cash';
    int? selectedBankAccountId = bankAccounts.isNotEmpty ? (bankAccounts.first['id'] as int?) : null;
    if (bankAccounts.isNotEmpty) {
      bankNameCtrl.text = bankAccounts.first['bank_name']?.toString() ?? '';
      accNoCtrl.text = bankAccounts.first['account_number']?.toString() ?? '';
    }

    String title = 'Add Entry';
    if (type == 'GIVEN') title = '🟢 Give Loan (قرضہ دیا)';
    if (type == 'GIVEN_RETURN') title = '📥 Receive Return (واپسی وصول کی)';
    if (type == 'TAKEN') title = '🔴 Take Loan (قرضہ لیا)';
    if (type == 'TAKEN_RETURN') title = '↩ Return / Repay Loan (واپسی ادا کی)';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: loc?.amountRsRequired ?? 'Amount (Rs.) *',
                      prefixIcon: const Icon(Icons.attach_money),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(_dateFmt.format(date)),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setDialogState(() => date = picked);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(loc?.paymentModeColon ?? 'Payment Mode:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setDialogState(() => paymentType = 'cash'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: paymentType == 'cash' ? Colors.green.shade50 : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: paymentType == 'cash' ? Colors.green : Colors.grey.shade300,
                                width: paymentType == 'cash' ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.money, size: 18, color: paymentType == 'cash' ? Colors.green : Colors.grey.shade700),
                                const SizedBox(width: 6),
                                Text(
                                  'Cash',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: paymentType == 'cash' ? Colors.green.shade800 : Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setDialogState(() => paymentType = 'bank'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: paymentType == 'bank' ? Colors.indigo.shade50 : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: paymentType == 'bank' ? Colors.indigo : Colors.grey.shade300,
                                width: paymentType == 'bank' ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.account_balance, size: 18, color: paymentType == 'bank' ? Colors.indigo : Colors.grey.shade700),
                                const SizedBox(width: 6),
                                Text(
                                  'Bank',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: paymentType == 'bank' ? Colors.indigo.shade800 : Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (paymentType == 'bank') ...[
                    const SizedBox(height: 12),
                    if (bankAccounts.isNotEmpty) ...[
                      DropdownButtonFormField<int>(
                        value: selectedBankAccountId,
                        decoration: InputDecoration(
                          labelText: loc?.selectBankAccount ?? 'Select Bank Account',
                          prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: bankAccounts.map((acc) {
                          final bName = acc['bank_name'] ?? 'Bank';
                          final bAcc = acc['account_number'] ?? '';
                          final bBal = (acc['balance'] as num?)?.toDouble() ?? 0.0;
                          return DropdownMenuItem<int>(
                            value: acc['id'] as int,
                            child: Text(
                              '$bName ($bAcc) - Bal: Rs ${bBal.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setDialogState(() {
                            selectedBankAccountId = val;
                            if (val != null) {
                              final matched = bankAccounts.firstWhere((a) => a['id'] == val, orElse: () => {});
                              bankNameCtrl.text = matched['bank_name']?.toString() ?? '';
                              accNoCtrl.text = matched['account_number']?.toString() ?? '';
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bankNameCtrl,
                            decoration: InputDecoration(
                              labelText: loc?.bankName ?? 'Bank Name',
                              prefixIcon: const Icon(Icons.account_balance),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: accNoCtrl,
                            decoration: InputDecoration(
                              labelText: loc?.accountNo ?? 'Account No',
                              prefixIcon: const Icon(Icons.tag),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: refCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.refChequeHash ?? 'Transaction Ref # / Cheque #',
                        prefixIcon: const Icon(Icons.receipt_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.notesRemarksOptional ?? 'Note / Remarks (Optional)',
                      prefixIcon: const Icon(Icons.notes),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0.0;
                if (amt <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(loc?.enterValidAmount ?? 'Please enter a valid amount')),
                  );
                  return;
                }

                await QarzaDao.insertTransaction(
                  businessId: _businessId!,
                  personId: widget.personId,
                  type: type,
                  amount: amt,
                  date: DateFormat('yyyy-MM-dd').format(date),
                  paymentMethod: paymentType == 'bank' ? 'BANK' : 'CASH',
                  paymentType: paymentType,
                  bankAccountId: paymentType == 'bank' ? selectedBankAccountId : null,
                  bankName: paymentType == 'bank' ? bankNameCtrl.text.trim() : null,
                  accountNumber: paymentType == 'bank' ? accNoCtrl.text.trim() : null,
                  transactionRef: paymentType == 'bank' ? refCtrl.text.trim() : null,
                  note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                );

                if (ctx.mounted) Navigator.pop(ctx);
                _loadData();
              },
              child: Text(loc?.saveEntry ?? 'Save Entry'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditPersonDialog() async {
    if (_person == null) return;

    final nameCtrl = TextEditingController(text: _person!['name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: _person!['phone']?.toString() ?? '');
    final addressCtrl = TextEditingController(text: _person!['address']?.toString() ?? '');
    final noteCtrl = TextEditingController(text: _person!['notes']?.toString() ?? '');
    String selectedType = _person!['type']?.toString().toUpperCase() ?? 'BOTH';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(loc?.editPersonDetails ?? 'Edit Person Details', style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: loc?.personNameRequired ?? 'Person Name *', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  decoration: InputDecoration(labelText: loc?.phone ?? 'Phone', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressCtrl,
                  decoration: InputDecoration(labelText: loc?.addressCnicOptional ?? 'Address / CNIC', border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: InputDecoration(labelText: loc?.category ?? 'Category', border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem(value: 'BOTH', child: Text(loc?.both ?? 'Both')),
                    DropdownMenuItem(value: 'GIVEN', child: Text(loc?.given ?? 'Given')),
                    DropdownMenuItem(value: 'TAKEN', child: Text(loc?.taken ?? 'Taken')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(labelText: loc?.noteOptional ?? 'Notes', border: const OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await QarzaDao.updatePerson(
                  widget.personId,
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                  address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                  type: selectedType,
                  notes: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadData();
              },
              child: Text(loc?.update ?? 'Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeletePerson() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc?.deletePersonQuestion ?? 'Delete Person?'),
        content: Text(loc?.deletePersonConfirmMsg ?? 'Are you sure you want to delete this person and all associated transaction records?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc?.cancel ?? 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(loc?.delete ?? 'Delete'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await QarzaDao.deletePerson(widget.personId);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _deleteTx(int txId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc?.deleteEntryQuestion ?? 'Delete Entry?'),
        content: Text(loc?.deleteEntryConfirmMsg ?? 'Are you sure you want to delete this transaction entry?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc?.cancel ?? 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(loc?.delete ?? 'Delete'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await QarzaDao.deleteTransaction(txId);
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.personName, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textDark,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: AppColors.primary),
            tooltip: loc?.pdfStatement ?? 'PDF Statement',
            onPressed: () {
              if (_person != null) {
                QarzaPdfService.generateStatementPdf(
                  context: context,
                  person: _person!,
                  transactions: _transactions,
                  summary: _summary,
                  startDate: _startDate,
                  endDate: _endDate,
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: loc?.editPerson ?? 'Edit Person',
            onPressed: _showEditPersonDialog,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: loc?.deletePersonTitle ?? 'Delete Person',
            onPressed: _confirmDeletePerson,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileCard(),
                  const SizedBox(height: 16),
                  _buildActionButtons(),
                  const SizedBox(height: 16),
                  _buildDateFilter(),
                  const SizedBox(height: 16),
                  _buildLedgerSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileCard() {
    final loc = AppLocalizations.of(context);
    final phone = _person?['phone']?.toString() ?? '';
    final address = _person?['address']?.toString() ?? '';
    final notes = _person?['notes']?.toString() ?? '';
    final type = _person?['type']?.toString().toUpperCase() ?? 'BOTH';

    final netGiven = _summary['net_given'] ?? 0.0;
    final netTaken = _summary['net_taken'] ?? 0.0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  child: Text(
                    widget.personName.isNotEmpty ? widget.personName[0].toUpperCase() : '?',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.personName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (phone.isNotEmpty) Text('Phone: $phone', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                      if (address.isNotEmpty) Text('Address: $address', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                      if (notes.isNotEmpty) Text('Notes: $notes', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                if (type == 'GIVEN' || type == 'BOTH')
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(loc?.receivableGivenUpper ?? 'RECEIVABLE (Given)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green)),
                          const SizedBox(height: 4),
                          Text('PKR ${_currencyFmt.format(netGiven)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.green.shade800)),
                          const SizedBox(height: 4),
                          Text('Given: ${_currencyFmt.format(_summary['total_given'])} | Return: ${_currencyFmt.format(_summary['total_given_return'])}', style: TextStyle(fontSize: 10, color: Colors.green.shade900)),
                        ],
                      ),
                    ),
                  ),
                if (type == 'BOTH') const SizedBox(width: 12),
                if (type == 'TAKEN' || type == 'BOTH')
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(loc?.payableTakenUpper ?? 'PAYABLE (Taken)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red)),
                          const SizedBox(height: 4),
                          Text('PKR ${_currencyFmt.format(netTaken)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.red.shade800)),
                          const SizedBox(height: 4),
                          Text('Taken: ${_currencyFmt.format(_summary['total_taken'])} | Repaid: ${_currencyFmt.format(_summary['total_taken_return'])}', style: TextStyle(fontSize: 10, color: Colors.red.shade900)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    final loc = AppLocalizations.of(context);
    final type = _person?['type']?.toString().toUpperCase() ?? 'BOTH';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (type == 'GIVEN' || type == 'BOTH') ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.arrow_upward, size: 16),
            label: Text(loc?.giveLoanBtn ?? '+ Give Loan'),
            onPressed: () => _showAddTransactionDialog('GIVEN'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.input, size: 16),
            label: Text(loc?.returnReceivedBtn ?? '📥 Return Received'),
            onPressed: () => _showAddTransactionDialog('GIVEN_RETURN'),
          ),
        ],
        if (type == 'TAKEN' || type == 'BOTH') ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.arrow_downward, size: 16),
            label: Text(loc?.takeLoanBtn ?? '+ Take Loan'),
            onPressed: () => _showAddTransactionDialog('TAKEN'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.reply, size: 16),
            label: Text(loc?.repayReturnBtn ?? '↩ Repay / Return'),
            onPressed: () => _showAddTransactionDialog('TAKEN_RETURN'),
          ),
        ],
      ],
    );
  }

  Widget _buildDateFilter() {
    final loc = AppLocalizations.of(context);
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.filter_alt_outlined, size: 18, color: Colors.grey),
            const SizedBox(width: 8),
            Text(loc?.dateFilterColon ?? 'Date Filter:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const Spacer(),
            if (_startDate != null || _endDate != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _startDate = null;
                    _endDate = null;
                  });
                  _loadData();
                },
                child: Text(loc?.clear ?? 'Clear', style: const TextStyle(fontSize: 12, color: Colors.red)),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range, size: 14),
              label: Text(
                _startDate == null ? 'All Dates' : '${_dateFmt.format(_startDate!)} - ${_endDate != null ? _dateFmt.format(_endDate!) : 'Present'}',
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  initialDateRange: _startDate != null && _endDate != null
                      ? DateTimeRange(start: _startDate!, end: _endDate!)
                      : null,
                );
                if (range != null) {
                  setState(() {
                    _startDate = range.start;
                    _endDate = range.end;
                  });
                  _loadData();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLedgerSection() {
    final loc = AppLocalizations.of(context);
    if (_transactions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            const Icon(Icons.receipt_long_outlined, size: 48, color: Colors.grey),
            const SizedBox(height: 10),
            Text(loc?.noTransactionsRecorded ?? 'No Transactions Recorded', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 4),
            Text(loc?.useButtonsAboveToRecordEntry ?? 'Use the buttons above to record a loan or return entry.', style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      );
    }

    double runningBalance = 0.0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                'Transaction History / Ledger',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            const Divider(),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _transactions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final tx = _transactions[index];
                final type = tx['type']?.toString().toUpperCase() ?? '';
                final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                final date = tx['date']?.toString() ?? '';
                final note = tx['note']?.toString() ?? '';
                final method = tx['payment_method']?.toString() ?? 'CASH';

                String label = type;
                Color badgeColor = Colors.grey;
                IconData badgeIcon = Icons.swap_horiz;

                if (type == 'GIVEN') {
                  label = loc?.loanGiven ?? 'Loan Given';
                  badgeColor = Colors.green;
                  badgeIcon = Icons.arrow_upward;
                  runningBalance += amount;
                } else if (type == 'GIVEN_RETURN') {
                  label = loc?.returnReceivedTag ?? 'Return Received';
                  badgeColor = Colors.teal;
                  badgeIcon = Icons.input;
                  runningBalance -= amount;
                } else if (type == 'TAKEN') {
                  label = loc?.loanTaken ?? 'Loan Taken';
                  badgeColor = Colors.red;
                  badgeIcon = Icons.arrow_downward;
                  runningBalance += amount;
                } else if (type == 'TAKEN_RETURN') {
                  label = loc?.returnPaidTag ?? 'Return Paid';
                  badgeColor = Colors.orange;
                  badgeIcon = Icons.reply;
                  runningBalance -= amount;
                }

                final isBank = (tx['payment_type']?.toString().toLowerCase() == 'bank') || method == 'BANK';
                final bankName = tx['bank_name']?.toString() ?? '';
                final ref = tx['transaction_ref']?.toString() ?? '';
                final displayMethod = isBank ? (bankName.isNotEmpty ? 'Bank: $bankName' : 'BANK') : 'CASH';

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(badgeIcon, color: badgeColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: badgeColor,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: isBank ? Colors.indigo.withValues(alpha: 0.1) : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    displayMethod,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      color: isBank ? Colors.indigo.shade800 : Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              date,
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            if (ref.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text('Ref: $ref', style: TextStyle(fontSize: 10, color: Colors.blueGrey.shade600)),
                            ],
                            if (note.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(note, style: TextStyle(fontSize: 11, color: Colors.grey.shade800, fontStyle: FontStyle.italic)),
                            ],
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'PKR ${_currencyFmt.format(amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: badgeColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Bal: PKR ${_currencyFmt.format(runningBalance)}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                        onPressed: () => _deleteTx(tx['id'] as int),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
