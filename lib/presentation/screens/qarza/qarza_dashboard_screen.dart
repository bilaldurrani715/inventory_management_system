import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/qarza_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/screens/qarza/qarza_detail_screen.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class QarzaDashboardScreen extends StatefulWidget {
  const QarzaDashboardScreen({super.key});

  @override
  State<QarzaDashboardScreen> createState() => _QarzaDashboardScreenState();
}

class _QarzaDashboardScreenState extends State<QarzaDashboardScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  final _searchCtrl = TextEditingController();
  String _activeTab = 'ALL'; // 'ALL', 'GIVEN', 'TAKEN'
  bool _isLoading = true;

  int? _businessId;
  List<Map<String, dynamic>> _persons = [];
  Map<String, double> _overallSummary = {
    'total_given': 0.0,
    'total_given_return': 0.0,
    'net_given': 0.0,
    'total_taken': 0.0,
    'total_taken_return': 0.0,
    'net_taken': 0.0,
  };

  final _currencyFmt = NumberFormat('#,##0.00', 'en_US');

  @override
  void initState() {
    super.initState();
    _loadData();
    CloudSyncService().syncFinishedTrigger.addListener(_loadData);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadData);
    _searchCtrl.dispose();
    super.dispose();
  }


  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    _businessId = await UserDao.getActiveBusinessId();
    if (_businessId != null) {
      final summary = await QarzaDao.getOverallSummary(_businessId!);
      final list = await QarzaDao.getAllPersons(
        _businessId!,
        filterType: _activeTab,
        searchQuery: _searchCtrl.text,
      );
      if (mounted) {
        setState(() {
          _overallSummary = summary;
          _persons = list;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAddPersonDialog({String? prefillType}) async {
    if (_businessId == null) return;
    final bankAccounts = await BankAccountDao.getAllAccounts(_businessId!);

    final loc = AppLocalizations.of(context);
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();

    String selectedType = _activeTab == 'TAKEN' ? 'TAKEN' : (_activeTab == 'GIVEN' ? 'GIVEN' : 'BOTH');
    String? initialEntryType = selectedType == 'BOTH' ? 'GIVEN' : selectedType;
    String paymentType = 'cash'; // 'cash' | 'bank'
    int? selectedBankAccountId;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.person_add_alt_1, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Text(loc?.addQarzaPersonParty ?? 'Add Qarza Person / Party', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.personNameRequired ?? 'Person Name *',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.contacts, color: AppColors.primary),
                        tooltip: loc?.importFromContacts ?? 'Import from Contacts',
                        onPressed: () async {
                          final contact = await ContactHelper.pickContact();
                          if (contact != null) {
                            nameCtrl.text = contact['name'] ?? '';
                            if (contact['phone']?.isNotEmpty ?? false) {
                              phoneCtrl.text = contact['phone']!;
                            }
                            setDialogState(() {});
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: loc?.phoneNumberOptional ?? 'Phone Number (Optional)',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.addressCnicOptional ?? 'Address / CNIC (Optional)',
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(loc?.categoryDirectionColon ?? 'Category / Direction:', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Center(child: Text(loc?.both ?? 'Both')),
                          selected: selectedType == 'BOTH',
                          onSelected: (val) {
                            if (val) setDialogState(() => selectedType = 'BOTH');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(child: Text(loc?.qarzaDiyaGiven ?? 'Given (Lent)')),
                          selected: selectedType == 'GIVEN',
                          selectedColor: Colors.green.withValues(alpha: 0.2),
                          onSelected: (val) {
                            if (val) {
                              setDialogState(() {
                                selectedType = 'GIVEN';
                                initialEntryType = 'GIVEN';
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(child: Text(loc?.qarzaLiyaTaken ?? 'Taken (Borrowed)')),
                          selected: selectedType == 'TAKEN',
                          selectedColor: Colors.red.withValues(alpha: 0.2),
                          onSelected: (val) {
                            if (val) {
                              setDialogState(() {
                                selectedType = 'TAKEN';
                                initialEntryType = 'TAKEN';
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc?.openingBalanceInitialEntryOptional ?? 'Opening Balance / Initial Entry (Optional)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: loc?.initialAmountRs ?? 'Initial Amount (Rs.)',
                            prefixIcon: const Icon(Icons.attach_money),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (selectedType == 'BOTH')
                          Row(
                            children: [
                              Text(loc?.typeColon ?? 'Type:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Radio<String>(
                                value: 'GIVEN',
                                groupValue: initialEntryType,
                                onChanged: (v) => setDialogState(() => initialEntryType = v),
                              ),
                              Text(loc?.given ?? 'Given', style: const TextStyle(fontSize: 12)),
                              const SizedBox(width: 12),
                              Radio<String>(
                                value: 'TAKEN',
                                groupValue: initialEntryType,
                                onChanged: (v) => setDialogState(() => initialEntryType = v),
                              ),
                              Text(loc?.taken ?? 'Taken', style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.calendar_today, size: 16),
                                label: Text(DateFormat('dd MMM yyyy').format(selectedDate)),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: selectedDate,
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null) {
                                    setDialogState(() => selectedDate = picked);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(loc?.paymentModeColon ?? 'Payment Mode:', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 6),
                        ToggleButtons(
                          isSelected: [paymentType == 'cash', paymentType == 'bank'],
                          onPressed: (i) => setDialogState(() => paymentType = i == 0 ? 'cash' : 'bank'),
                          borderRadius: BorderRadius.circular(8),
                          selectedColor: Colors.white,
                          fillColor: AppColors.primary,
                          constraints: const BoxConstraints(minHeight: 36, minWidth: 90),
                          children: [
                            Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.money, size: 16), const SizedBox(width: 4), Text(loc?.cash ?? 'Cash')]),
                            Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.account_balance, size: 16), const SizedBox(width: 4), Text(loc?.bank ?? 'Bank')]),
                          ],
                        ),
                        if (paymentType == 'bank') ...[
                          const SizedBox(height: 10),
                          if (bankAccounts.isNotEmpty) ...[
                            DropdownButtonFormField<int>(
                              value: selectedBankAccountId,
                              decoration: InputDecoration(
                                labelText: loc?.selectBankAccount ?? 'Select Bank Account',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                              items: bankAccounts.map((b) {
                                final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
                                return DropdownMenuItem<int>(
                                  value: b['id'] as int,
                                  child: Text(
                                    '${b['bank_name']} (${b['account_number']}) - Rs ${CurrencyFormatter.format(bal)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                );
                              }).toList(),
                              onChanged: (id) {
                                setDialogState(() {
                                  selectedBankAccountId = id;
                                  if (id != null) {
                                    final b = bankAccounts.firstWhere((e) => e['id'] == id);
                                    bankCtrl.text = b['bank_name'] ?? '';
                                    accCtrl.text = b['account_number'] ?? '';
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 8),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: bankCtrl,
                                  decoration: InputDecoration(labelText: loc?.bankName ?? 'Bank Name', border: const OutlineInputBorder()),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: accCtrl,
                                  decoration: InputDecoration(labelText: loc?.accountHash ?? 'Account #', border: const OutlineInputBorder()),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: refCtrl,
                            decoration: InputDecoration(labelText: loc?.refChequeHash ?? 'Ref / Cheque #', border: const OutlineInputBorder()),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.notesRemarksOptional ?? 'Notes / Remarks (Optional)',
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(loc?.pleaseEnterName ?? 'Please enter a name')),
                  );
                  return;
                }

                final initAmt = double.tryParse(amountCtrl.text.trim()) ?? 0.0;

                await QarzaDao.insertPerson(
                  businessId: _businessId!,
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                  address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                  type: selectedType,
                  notes: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                  initialAmount: initAmt > 0 ? initAmt : null,
                  initialType: initAmt > 0 ? initialEntryType : null,
                  initialDate: DateFormat('yyyy-MM-dd').format(selectedDate),
                  initialPaymentType: paymentType,
                  initialPaymentMethod: paymentType == 'bank' ? 'BANK' : 'CASH',
                  initialBankAccountId: paymentType == 'bank' ? selectedBankAccountId : null,
                  initialBankName: paymentType == 'bank' ? bankCtrl.text.trim() : null,
                  initialAccountNumber: paymentType == 'bank' ? accCtrl.text.trim() : null,
                  initialTransactionRef: paymentType == 'bank' ? refCtrl.text.trim() : null,
                  initialNote: 'Opening Balance',
                );

                if (ctx.mounted) Navigator.pop(ctx);
                _loadData();
              },
              child: Text(loc?.savePerson ?? 'Save Person'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQuickEntryDialog(Map<String, dynamic> person) async {
    final bankAccounts = await BankAccountDao.getAllAccounts(_businessId!);

    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    DateTime date = DateTime.now();

    String paymentType = 'cash'; // 'cash' | 'bank'
    int? selectedBankAccountId;

    final personType = person['type']?.toString().toUpperCase() ?? 'BOTH';
    String txType = personType == 'TAKEN' ? 'TAKEN' : 'GIVEN';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'New Entry: ${person['name']}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc?.entryActionColon ?? 'Entry Action:', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: txType,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: [
                      DropdownMenuItem(value: 'GIVEN', child: Text('🟢 ${loc?.giveLoan ?? "Give Loan (We Lent)"}')),
                      DropdownMenuItem(value: 'GIVEN_RETURN', child: Text('📥 ${loc?.returnReceived ?? "Return Received (Received Back)"}')),
                      DropdownMenuItem(value: 'TAKEN', child: Text('🔴 ${loc?.takeLoan ?? "Take Loan (We Borrowed)"}')),
                      DropdownMenuItem(value: 'TAKEN_RETURN', child: Text('↩ ${loc?.returnPaid ?? "Return Paid (Paid Back)"}')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => txType = v);
                    },
                  ),
                  const SizedBox(height: 12),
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
                          label: Text(DateFormat('dd MMM yyyy').format(date)),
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
                  Text(loc?.paymentModeColon ?? 'Payment Mode:', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 6),
                  ToggleButtons(
                    isSelected: [paymentType == 'cash', paymentType == 'bank'],
                    onPressed: (i) => setDialogState(() => paymentType = i == 0 ? 'cash' : 'bank'),
                    borderRadius: BorderRadius.circular(8),
                    selectedColor: Colors.white,
                    fillColor: AppColors.primary,
                    constraints: const BoxConstraints(minHeight: 36, minWidth: 90),
                    children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.money, size: 16), const SizedBox(width: 4), Text(loc?.cash ?? 'Cash')]),
                      Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.account_balance, size: 16), const SizedBox(width: 4), Text(loc?.bank ?? 'Bank')]),
                    ],
                  ),
                  if (paymentType == 'bank') ...[
                    const SizedBox(height: 10),
                    if (bankAccounts.isNotEmpty) ...[
                      DropdownButtonFormField<int>(
                        value: selectedBankAccountId,
                        decoration: InputDecoration(
                          labelText: loc?.selectBankAccount ?? 'Select Bank Account',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: bankAccounts.map((b) {
                          final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
                          return DropdownMenuItem<int>(
                            value: b['id'] as int,
                            child: Text(
                              '${b['bank_name']} (${b['account_number']}) - Rs ${CurrencyFormatter.format(bal)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          );
                        }).toList(),
                        onChanged: (id) {
                          setDialogState(() {
                            selectedBankAccountId = id;
                            if (id != null) {
                              final b = bankAccounts.firstWhere((e) => e['id'] == id);
                              bankCtrl.text = b['bank_name'] ?? '';
                              accCtrl.text = b['account_number'] ?? '';
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bankCtrl,
                            decoration: InputDecoration(labelText: loc?.bankName ?? 'Bank Name', border: const OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: accCtrl,
                            decoration: InputDecoration(labelText: loc?.accountHash ?? 'Account #', border: const OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: refCtrl,
                      decoration: InputDecoration(labelText: loc?.refChequeHash ?? 'Ref / Cheque #', border: const OutlineInputBorder()),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: loc?.noteRefOptional ?? 'Note / Description (Optional)',
                      prefixIcon: const Icon(Icons.note_alt_outlined),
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
                  personId: person['id'] as int,
                  type: txType,
                  amount: amt,
                  date: DateFormat('yyyy-MM-dd').format(date),
                  paymentType: paymentType,
                  paymentMethod: paymentType == 'bank' ? 'BANK' : 'CASH',
                  bankAccountId: paymentType == 'bank' ? selectedBankAccountId : null,
                  bankName: paymentType == 'bank' ? bankCtrl.text.trim() : null,
                  accountNumber: paymentType == 'bank' ? accCtrl.text.trim() : null,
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: isDesktop
              ? null
              : AppBar(
                  title: Text(loc?.qarzaManagement ?? 'Qarza Management', style: const TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.textDark,
                  elevation: 1,
                ),
          drawer: isDesktop ? null : const Sidebar(activeRoute: AppRoutes.qarzaHome),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.person_add),
            label: Text(loc?.addQarzaPerson ?? 'Add Person'),
            onPressed: _showAddPersonDialog,
          ),
          body: Row(
            children: [
              if (isDesktop) const Sidebar(activeRoute: AppRoutes.qarzaHome),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildHeader(isDesktop),
                              const SizedBox(height: 20),
                              _buildSummaryCards(isDesktop),
                              const SizedBox(height: 24),
                              _buildFilterBar(),
                              const SizedBox(height: 16),
                              _buildPersonsList(),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(bool isDesktop) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Qarza Management (قرضہ مینجمنٹ)',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Track loans taken (payables) and loans given (receivables) separately with dates and balances',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
        if (isDesktop)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.person_add),
            label: Text(loc?.addNewPerson ?? 'Add New Person', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: _showAddPersonDialog,
          ),
      ],
    );
  }

  Widget _buildSummaryCards(bool isDesktop) {
    final netGiven = _overallSummary['net_given'] ?? 0.0;
    final netTaken = _overallSummary['net_taken'] ?? 0.0;

    final card1 = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade700, Colors.teal.shade800],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'QARZA DIYA (Given / Receivables)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('قرضہ دیا', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'PKR ${_currencyFmt.format(netGiven)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Remaining to Receive Back (وصول کرنا باقی ہے)',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Given: PKR ${_currencyFmt.format(_overallSummary['total_given'] ?? 0.0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              Text(
                'Received: PKR ${_currencyFmt.format(_overallSummary['total_given_return'] ?? 0.0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );

    final card2 = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red.shade700, Colors.deepOrange.shade800],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.arrow_downward_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'QARZA LIYA (Taken / Payables)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('قرضہ لیا', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'PKR ${_currencyFmt.format(netTaken)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Remaining to Pay Back (واپسی ادا کرنا ہے)',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Taken: PKR ${_currencyFmt.format(_overallSummary['total_taken'] ?? 0.0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              Text(
                'Repaid: PKR ${_currencyFmt.format(_overallSummary['total_taken_return'] ?? 0.0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Row(
        children: [
          Expanded(child: card1),
          const SizedBox(width: 20),
          Expanded(child: card2),
        ],
      );
    } else {
      return Column(
        children: [
          card1,
          const SizedBox(height: 14),
          card2,
        ],
      );
    }
  }

  Widget _buildFilterBar() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => _loadData(),
                    decoration: InputDecoration(
                      hintText: loc?.searchByNameOrPhone ?? 'Search by name or phone...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                _loadData();
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildTabChip('ALL', 'All Persons (${_persons.length})'),
                  const SizedBox(width: 8),
                  _buildTabChip('GIVEN', '🟢 ${loc?.qarzaDiyaGiven ?? "Given"}'),
                  const SizedBox(width: 8),
                  _buildTabChip('TAKEN', '🔴 ${loc?.qarzaLiyaTaken ?? "Taken"}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabChip(String tabKey, String label) {
    final isSelected = _activeTab == tabKey;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.white : AppColors.textDark,
          fontSize: 13,
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: Colors.grey.shade100,
      onSelected: (val) {
        if (val) {
          setState(() => _activeTab = tabKey);
          _loadData();
        }
      },
    );
  }

  Widget _buildPersonsList() {
    final loc = AppLocalizations.of(context);
    if (_persons.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(Icons.person_search, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'No Qarza Persons Found',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark),
            ),
            const SizedBox(height: 6),
            Text(
              'Click "Add Person" to start tracking loans given and taken.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _persons.length,
      itemBuilder: (context, index) {
        final p = _persons[index];
        final name = p['name']?.toString() ?? 'N/A';
        final phone = p['phone']?.toString() ?? '';
        final netGiven = (p['net_given_balance'] as num?)?.toDouble() ?? 0.0;
        final netTaken = (p['net_taken_balance'] as num?)?.toDouble() ?? 0.0;
        final type = p['type']?.toString().toUpperCase() ?? 'BOTH';

        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QarzaDetailScreen(
                    personId: p['id'] as int,
                    personName: name,
                  ),
                ),
              ).then((_) => _loadData());
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildTypeTag(type),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (phone.isNotEmpty)
                          Row(
                            children: [
                              Icon(Icons.phone, size: 13, color: Colors.grey.shade600),
                              const SizedBox(width: 4),
                              Text(phone, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (netGiven > 0 || type == 'GIVEN')
                        Row(
                          children: [
                            Text(loc?.receivableColon ?? 'Receivable: ', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            Text(
                              'PKR ${_currencyFmt.format(netGiven)}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: netGiven > 0 ? Colors.green.shade700 : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      if (netTaken > 0 || type == 'TAKEN') ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(loc?.payableColon ?? 'Payable: ', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            Text(
                              'PKR ${_currencyFmt.format(netTaken)}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: netTaken > 0 ? Colors.red.shade700 : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          InkWell(
                            onTap: () => _showQuickEntryDialog(p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.add, size: 14, color: AppColors.primary),
                                  const SizedBox(width: 2),
                                  Text(loc?.entry ?? 'Entry', style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTypeTag(String type) {
    final loc = AppLocalizations.of(context);
    Color bg = Colors.blue.shade50;
    Color fg = Colors.blue.shade700;
    String label = 'Both';

    if (type == 'GIVEN') {
      bg = Colors.green.shade50;
      fg = Colors.green.shade700;
      label = loc?.given ?? 'Given';
    } else if (type == 'TAKEN') {
      bg = Colors.red.shade50;
      fg = Colors.red.shade700;
      label = loc?.taken ?? 'Taken';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }
}
