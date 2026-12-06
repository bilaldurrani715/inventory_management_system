import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';
import 'package:inventory_management_system/data/daos/cash_book_dao.dart';
import 'package:inventory_management_system/data/daos/investor_dao.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

class CashInOutBottomSheet extends StatefulWidget {
  final bool isCashIn;
  final VoidCallback onSaved;

  const CashInOutBottomSheet({
    super.key,
    required this.isCashIn,
    required this.onSaved,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isCashIn,
    required VoidCallback onSaved,
  }) {
    final isDesktop = MediaQuery.of(context).size.width >= 700;

    if (isDesktop) {
      return showDialog(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: CashInOutBottomSheet(
              isCashIn: isCashIn,
              onSaved: onSaved,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CashInOutBottomSheet(
        isCashIn: isCashIn,
        onSaved: onSaved,
      ),
    );
  }

  @override
  State<CashInOutBottomSheet> createState() => _CashInOutBottomSheetState();
}

class _CashInOutBottomSheetState extends State<CashInOutBottomSheet> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _expenseTitleCtrl = TextEditingController();
  final TextEditingController _manualBankNameCtrl = TextEditingController();
  final TextEditingController _manualAccountNoCtrl = TextEditingController();

  late String _selectedType;
  String _expenseCategory = 'General';
  DateTime _selectedDate = DateTime.now();

  String _paymentMode = 'cash'; // 'cash' | 'bank'
  int? _selectedBankAccountId;

  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _investors = [];
  List<Map<String, dynamic>> _bankAccounts = [];

  int? _selectedCustomerId;
  int? _selectedSupplierId;
  int? _selectedInvestorId;

  int _businessId = 1;
  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _expenseCategories = [
    'General',
    'Fuel',
    'Salary',
    'Utilities',
    'Rent',
    'Office',
    'Maintenance',
    'Food / Refreshment',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _selectedType = widget.isCashIn ? 'own' : 'expense';
    _loadInitialData();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _expenseTitleCtrl.dispose();
    _manualBankNameCtrl.dispose();
    _manualAccountNoCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final bId = await UserDao.getActiveBusinessId();
    _businessId = bId;

    final parties = await PartyDao.getAll(_businessId);
    final customers = parties.where((p) => p['type'] == 'customer').toList();
    final suppliers = parties.where((p) => p['type'] == 'supplier').toList();

    List<Map<String, dynamic>> investors = [];
    if (InvoiceTemplateConfig.showInvestors) {
      investors = await InvestorDao.getAll(_businessId);
    }

    final banks = await BankAccountDao.getAllAccounts(_businessId);

    if (!mounted) return;
    setState(() {
      _customers = customers;
      _suppliers = suppliers;
      _investors = investors;
      _bankAccounts = banks;

      if (_bankAccounts.isNotEmpty) {
        _selectedBankAccountId = _bankAccounts.first['id'] as int;
      }

      if (_customers.isNotEmpty) {
        _selectedCustomerId = _customers.first['id'] as int;
      }
      if (_suppliers.isNotEmpty) {
        _selectedSupplierId = _suppliers.first['id'] as int;
      }

      if (_investors.isNotEmpty) {
        _selectedInvestorId = _investors.first['id'] as int;
      }

      _isLoading = false;
    });
  }

  Map<String, dynamic>? get _selectedCustomer {
    return _customers.firstWhere(
      (p) => p['id'] == _selectedCustomerId,
      orElse: () => <String, dynamic>{},
    );
  }

  Map<String, dynamic>? get _selectedSupplier {
    return _suppliers.firstWhere(
      (p) => p['id'] == _selectedSupplierId,
      orElse: () => <String, dynamic>{},
    );
  }

  Map<String, dynamic>? get _selectedInvestor {
    return _investors.firstWhere(
      (i) => i['id'] == _selectedInvestorId,
      orElse: () => <String, dynamic>{},
    );
  }

  Map<String, dynamic>? get _selectedBankAccount {
    return _bankAccounts.firstWhere(
      (b) => b['id'] == _selectedBankAccountId,
      orElse: () => <String, dynamic>{},
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final double amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.enterValidAmountGreaterThanZero ?? 'Please enter a valid amount greater than 0')),
      );
      return;
    }

    final bool isBank = _paymentMode == 'bank';
    final manualBankName = _manualBankNameCtrl.text.trim();
    final manualAccountNo = _manualAccountNoCtrl.text.trim();

    if (isBank && _bankAccounts.isEmpty && manualBankName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.enterBankName ?? 'Please enter bank name')),
      );
      return;
    }

    if (isBank && _bankAccounts.isNotEmpty && _selectedBankAccount == null && manualBankName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.selectBankAccountOrEnterBankName ?? 'Please select a bank account or enter bank name')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final String note = _noteCtrl.text.trim();

      if (widget.isCashIn) {
        // Cash In Flow
        if (_selectedType == 'customer') {
          if (_selectedCustomerId == null) throw Exception(loc?.pleaseSelectCustomer ?? 'Please select a customer');
          final pName = _selectedCustomer?['name'] ?? 'Customer';
          await CashBookDao.recordPartyEntry(
            businessId: _businessId,
            partyId: _selectedCustomerId!,
            partyName: pName,
            isCustomer: true,
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Received in Cash Book',
            date: _selectedDate,
          );
        } else if (_selectedType == 'investor') {
          if (_selectedInvestorId == null) throw Exception(loc?.pleaseSelectInvestor ?? 'Please select an investor');
          final iName = _selectedInvestor?['name'] ?? 'Investor';
          await CashBookDao.recordInvestorEntry(
            businessId: _businessId,
            investorId: _selectedInvestorId!,
            investorName: iName,
            type: 'in',
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Investment Deposit',
            date: _selectedDate,
          );
        } else {
          // Direct Cash In / Own
          await CashBookDao.recordDirectEntry(
            businessId: _businessId,
            type: 'in',
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Direct Inflow',
            date: _selectedDate,
          );
        }
      } else {
        // Cash Out Flow
        if (_selectedType == 'expense') {
          final title = _expenseTitleCtrl.text.trim().isNotEmpty
              ? _expenseTitleCtrl.text.trim()
              : _expenseCategory;
          await CashBookDao.recordExpenseEntry(
            businessId: _businessId,
            title: title,
            category: _expenseCategory,
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note,
            date: _selectedDate,
          );
        } else if (_selectedType == 'supplier') {
          if (_selectedSupplierId == null) throw Exception(loc?.pleaseSelectSupplier ?? 'Please select a supplier');
          final sName = _selectedSupplier?['name'] ?? 'Supplier';
          await CashBookDao.recordPartyEntry(
            businessId: _businessId,
            partyId: _selectedSupplierId!,
            partyName: sName,
            isCustomer: false,
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Paid in Cash Book',
            date: _selectedDate,
          );
        } else if (_selectedType == 'investor') {
          if (_selectedInvestorId == null) throw Exception(loc?.pleaseSelectInvestor ?? 'Please select an investor');
          final iName = _selectedInvestor?['name'] ?? 'Investor';
          await CashBookDao.recordInvestorEntry(
            businessId: _businessId,
            investorId: _selectedInvestorId!,
            investorName: iName,
            type: 'out',
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Investor Return / Payout',
            date: _selectedDate,
          );
        } else {
          // Direct Cash Out / Own
          await CashBookDao.recordDirectEntry(
            businessId: _businessId,
            type: 'out',
            amount: amount,
            isBank: isBank,
            bankAccount: _selectedBankAccount,
            manualBankName: manualBankName.isNotEmpty ? manualBankName : null,
            manualAccountNumber: manualAccountNo.isNotEmpty ? manualAccountNo : null,
            note: note.isNotEmpty ? note : 'Direct Outflow',
            date: _selectedDate,
          );
        }
      }

      if (!mounted) return;
      Navigator.pop(context);
      widget.onSaved();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: widget.isCashIn ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          content: Text(
            '${widget.isCashIn ? (loc?.cashIn ?? "Cash In") : (loc?.cashOut ?? "Cash Out")} of Rs ${CurrencyFormatter.format(amount)} ${loc?.savedSuccessfully ?? "saved successfully"}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCashIn = widget.isCashIn;
    final primaryColor = isCashIn ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final loc = AppLocalizations.of(context);

    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final isDesktop = mediaQuery.size.width >= 700;

    return Container(
      constraints: BoxConstraints(
        maxHeight: mediaQuery.size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: isDesktop
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: _isLoading
          ? const SizedBox(
              height: 250,
              child: Center(child: CircularProgressIndicator()),
            )
          : Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Top Drag Handle (Mobile only)
                  if (!isDesktop)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),

                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isCashIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                            color: primaryColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isCashIn ? (loc?.cashInReceived ?? 'Cash In (Received)') : (loc?.cashOutPayment ?? 'Cash Out (Payment)'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                isCashIn
                                    ? (loc?.recordMoneyReceivedDesc ?? 'Record money received into cash or bank')
                                    : (loc?.recordPaymentGivenDesc ?? 'Record payment given to supplier, expense, or investor'),
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.grey),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1),

                  // Content
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. AMOUNT HERO INPUT
                          _buildAmountHero(primaryColor),

                          const SizedBox(height: 16),

                          // 2. CATEGORY / TARGET SELECTOR
                          _buildCategorySelector(),

                          const SizedBox(height: 16),

                          // 3. TARGET DETAIL SELECTION
                          _buildTargetDetails(),

                          const SizedBox(height: 16),

                          // 4. ACCOUNT DESTINATION (Cash vs Bank)
                          _buildDestinationSelector(),

                          const SizedBox(height: 16),

                          // 5. DATE & NOTE
                          _buildDateAndNoteSection(),

                          const SizedBox(height: 22),

                          // 6. SUBMIT BUTTON
                          _buildSubmitButton(primaryColor, isCashIn),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // -------------------------------------------------------------
  // AMOUNT HERO INPUT
  // -------------------------------------------------------------
  Widget _buildAmountHero(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: primaryColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.isCashIn ? (loc?.amountReceivedUpper ?? 'AMOUNT RECEIVED') : (loc?.amountPaidUpper ?? 'AMOUNT PAID'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'PKR',
                  style: TextStyle(fontSize: 10, color: primaryColor, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _amountCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              hintText: '0.00',
              hintStyle: TextStyle(
                color: primaryColor.withOpacity(0.35),
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
              prefixText: 'Rs ',
              prefixStyle: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return loc?.amountIsRequired ?? 'Amount is required';
              final val = double.tryParse(v.trim());
              if (val == null || val <= 0) return loc?.enterValidAmount ?? 'Please enter a valid amount';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // CATEGORY / SOURCE SELECTOR
  // -------------------------------------------------------------
  Widget _buildCategorySelector() {
    final showInvestors = InvoiceTemplateConfig.showInvestors;

    List<Map<String, dynamic>> options;
    if (widget.isCashIn) {
      options = [
        {'id': 'own', 'label': loc?.ownDirect ?? 'Own / Direct', 'icon': Icons.account_balance_wallet_outlined},
        {'id': 'customer', 'label': loc?.customer ?? 'Customer', 'icon': Icons.people_alt_outlined},
        if (showInvestors) {'id': 'investor', 'label': loc?.investor ?? 'Investor', 'icon': Icons.handshake_outlined},
      ];
    } else {
      options = [
        {'id': 'expense', 'label': loc?.expense ?? 'Expense', 'icon': Icons.receipt_long_outlined},
        {'id': 'supplier', 'label': loc?.supplier ?? 'Supplier', 'icon': Icons.local_shipping_outlined},
        if (showInvestors) {'id': 'investor', 'label': loc?.investorReturn ?? 'Investor (Return)', 'icon': Icons.handshake_outlined},
        {'id': 'own', 'label': loc?.directOut ?? 'Direct Out', 'icon': Icons.arrow_outward_rounded},
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          loc?.selectCategoryType ?? 'Select Category / Type',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final isSelected = _selectedType == opt['id'];
            final color = widget.isCashIn ? const Color(0xFF10B981) : AppColors.primary;

            return ChoiceChip(
              showCheckmark: false,
              avatar: Icon(
                opt['icon'] as IconData,
                size: 16,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
              label: Text(
                opt['label'] as String,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : const Color(0xFF1E293B),
                  fontSize: 13,
                ),
              ),
              selected: isSelected,
              selectedColor: color,
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              side: BorderSide(
                color: isSelected ? color : Colors.grey.shade200,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedType = opt['id'] as String;
                    if (_selectedType == 'customer' && _customers.isNotEmpty && _selectedCustomerId == null) {
                      _selectedCustomerId = _customers.first['id'] as int;
                    }
                    if (_selectedType == 'supplier' && _suppliers.isNotEmpty && _selectedSupplierId == null) {
                      _selectedSupplierId = _suppliers.first['id'] as int;
                    }
                    if (_selectedType == 'investor' && _investors.isNotEmpty && _selectedInvestorId == null) {
                      _selectedInvestorId = _investors.first['id'] as int;
                    }
                  });
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // SEARCHABLE SELECTION DIALOG (Customer / Supplier / Investor)
  // -------------------------------------------------------------
  Future<Map<String, dynamic>?> _openSearchDialog({
    required String title,
    required String type, // 'customer' | 'supplier' | 'investor'
    required List<Map<String, dynamic>> items,
    int? currentSelectedId,
  }) async {
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> filteredList = List.from(items);

    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            void onSearchChanged(String q) {
              final query = q.trim().toLowerCase();
              setDialogState(() {
                if (query.isEmpty) {
                  filteredList = List.from(items);
                } else {
                  filteredList = items.where((item) {
                    final name = (item['name'] ?? '').toString().toLowerCase();
                    final phone = (item['phone'] ?? '').toString().toLowerCase();
                    final city = (item['city'] ?? item['address'] ?? '').toString().toLowerCase();
                    final idStr = (item['id'] ?? '').toString().toLowerCase();
                    return name.contains(query) ||
                        phone.contains(query) ||
                        city.contains(query) ||
                        idStr.contains(query);
                  }).toList();
                }
              });
            }

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Container(
                width: 480,
                constraints: const BoxConstraints(maxHeight: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              type == 'customer'
                                  ? Icons.people_alt_outlined
                                  : type == 'supplier'
                                      ? Icons.local_shipping_outlined
                                      : Icons.handshake_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.grey),
                            splashRadius: 20,
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ],
                      ),
                    ),

                    // Search Input
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: searchCtrl,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: '${loc?.search ?? "Search"} $type ${loc?.byNamePhone ?? "by name, phone..."}',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    onSearchChanged('');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                          ),
                        ),
                        onChanged: onSearchChanged,
                      ),
                    ),

                    const SizedBox(height: 8),
                    const Divider(height: 1),

                    // List of Parties
                    Expanded(
                      child: filteredList.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.search_off_rounded, size: 40, color: Colors.grey.shade400),
                                    const SizedBox(height: 8),
                                    Text(
                                      loc?.noMatchingFound(type) ?? 'No matching $type found',
                                      style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filteredList.length,
                              separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                              itemBuilder: (context, idx) {
                                final item = filteredList[idx];
                                final isSelected = item['id'] == currentSelectedId;
                                final name = (item['name'] ?? (loc?.unnamed ?? 'Unnamed')).toString();
                                final bal = (item['balance'] as num?)?.toDouble() ?? 0.0;
                                final phone = (item['phone'] ?? '').toString();

                                String balanceLabel;
                                Color balanceColor;
                                if (type == 'customer') {
                                  balanceLabel = bal > 0
                                      ? '${loc?.due ?? "Due"}: Rs ${CurrencyFormatter.format(bal)}'
                                      : (bal < 0 ? '${loc?.advanceShort ?? "Adv"}: Rs ${CurrencyFormatter.format(bal.abs())}' : (loc?.settled ?? 'Settled'));
                                  balanceColor = bal > 0 ? const Color(0xFF059669) : Colors.grey.shade600;
                                } else if (type == 'supplier') {
                                  balanceLabel = bal > 0
                                      ? '${loc?.payableColon ?? "Payable:"} Rs ${CurrencyFormatter.format(bal)}'
                                      : (bal < 0 ? '${loc?.advanceShort ?? "Adv"}: Rs ${CurrencyFormatter.format(bal.abs())}' : (loc?.settled ?? 'Settled'));
                                  balanceColor = bal > 0 ? const Color(0xFFDC2626) : Colors.grey.shade600;
                                } else {
                                  balanceLabel = '${loc?.balanceColon ?? "Balance:"} Rs ${CurrencyFormatter.format(bal)}';
                                  balanceColor = const Color(0xFF4F46E5);
                                }

                                return ListTile(
                                  dense: true,
                                  selected: isSelected,
                                  selectedTileColor: AppColors.primary.withOpacity(0.06),
                                  leading: CircleAvatar(
                                    radius: 18,
                                    backgroundColor: isSelected
                                        ? AppColors.primary
                                        : AppColors.primary.withOpacity(0.1),
                                    child: Text(
                                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      color: const Color(0xFF0F172A),
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: phone.isNotEmpty
                                      ? Text(
                                          phone,
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                        )
                                      : null,
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: balanceColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          balanceLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: balanceColor,
                                          ),
                                        ),
                                      ),
                                      if (isSelected) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
                                      ],
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.pop(dialogCtx, item);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // -------------------------------------------------------------
  // TARGET DETAILS
  // -------------------------------------------------------------
  Widget _buildTargetDetails() {
    if (_selectedType == 'customer') {
      return _buildCustomerDropdown();
    } else if (_selectedType == 'supplier') {
      return _buildSupplierDropdown();
    } else if (_selectedType == 'investor') {
      return _buildInvestorDropdown();
    } else if (_selectedType == 'expense') {
      return _buildExpenseFields();
    }
    return const SizedBox.shrink();
  }

  Widget _buildCustomerDropdown() {
    if (_customers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Text(loc?.noCustomersFoundAddParty ?? 'No customers found. Add customers in Party Ledger.', style: const TextStyle(fontSize: 12)),
      );
    }

    final selectedCustomer = _selectedCustomer;
    final balance = (selectedCustomer?['balance'] as num?)?.toDouble() ?? 0.0;
    final selectedName = selectedCustomer?['name'] ?? (loc?.selectCustomer ?? 'Select Customer');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final result = await _openSearchDialog(
              title: loc?.selectCustomer ?? 'Select Customer',
              type: 'customer',
              items: _customers,
              currentSelectedId: _selectedCustomerId,
            );
            if (result != null && mounted) {
              setState(() => _selectedCustomerId = result['id'] as int);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: loc?.selectCustomer ?? 'Select Customer',
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_rounded, size: 14, color: Color(0xFF475569)),
                        const SizedBox(width: 4),
                        Text(loc?.search ?? 'Search', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  const SizedBox(width: 4),
                ],
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: Text(
              _selectedCustomerId == null
                  ? (loc?.tapToSearchSelectCustomer ?? 'Tap to search & select customer')
                  : '$selectedName (${loc?.due ?? "Due"}: Rs ${CurrencyFormatter.format(balance)})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: _selectedCustomerId == null ? FontWeight.normal : FontWeight.w600,
                color: _selectedCustomerId == null ? Colors.grey.shade600 : const Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (selectedCustomer != null && _selectedCustomerId != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              balance > 0
                  ? '${loc?.receivableFrom ?? "Receivable from"} ${selectedCustomer['name']}: Rs ${CurrencyFormatter.format(balance)}'
                  : (balance < 0
                      ? '${loc?.advanceWith ?? "Advance with"} ${selectedCustomer['name']}: Rs ${CurrencyFormatter.format(balance.abs())}'
                      : (loc?.customerBalanceIsSettled ?? 'Customer balance is settled.')),
              style: TextStyle(
                fontSize: 12,
                color: balance > 0 ? const Color(0xFF059669) : Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSupplierDropdown() {
    if (_suppliers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Text(loc?.noSuppliersFoundAddParty ?? 'No suppliers found. Add suppliers in Party Ledger.', style: const TextStyle(fontSize: 12)),
      );
    }

    final selectedSupplier = _selectedSupplier;
    final balance = (selectedSupplier?['balance'] as num?)?.toDouble() ?? 0.0;
    final selectedName = selectedSupplier?['name'] ?? (loc?.selectSupplier ?? 'Select Supplier');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final result = await _openSearchDialog(
              title: loc?.selectSupplier ?? 'Select Supplier',
              type: 'supplier',
              items: _suppliers,
              currentSelectedId: _selectedSupplierId,
            );
            if (result != null && mounted) {
              setState(() => _selectedSupplierId = result['id'] as int);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: loc?.selectSupplier ?? 'Select Supplier',
              prefixIcon: const Icon(Icons.local_shipping_outlined, size: 20),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_rounded, size: 14, color: Color(0xFF475569)),
                        const SizedBox(width: 4),
                        Text(AppLocalizations.of(context)?.searchHint ?? 'Search', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  const SizedBox(width: 4),
                ],
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: Text(
              _selectedSupplierId == null
                  ? (loc?.tapToSearchSelectSupplier ?? 'Tap to search & select supplier')
                  : '$selectedName (${loc?.payableColon ?? "Payable:"} Rs ${CurrencyFormatter.format(balance)})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: _selectedSupplierId == null ? FontWeight.normal : FontWeight.w600,
                color: _selectedSupplierId == null ? Colors.grey.shade600 : const Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (selectedSupplier != null && _selectedSupplierId != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              balance > 0
                  ? '${loc?.payableTo ?? "Payable to"} ${selectedSupplier['name']}: Rs ${CurrencyFormatter.format(balance)}'
                  : (balance < 0
                      ? '${loc?.advanceTo ?? "Advance to"} ${selectedSupplier['name']}: Rs ${CurrencyFormatter.format(balance.abs())}'
                      : (loc?.supplierBalanceIsSettled ?? 'Supplier balance is settled.')),
              style: TextStyle(
                fontSize: 12,
                color: balance > 0 ? const Color(0xFFDC2626) : Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInvestorDropdown() {
    if (_investors.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Text(loc?.noInvestorsFoundAddFirst ?? 'No investors found. Add investors from the Investors screen.', style: const TextStyle(fontSize: 12)),
      );
    }

    final selectedInv = _selectedInvestor;
    final balance = (selectedInv?['balance'] as num?)?.toDouble() ?? 0.0;
    final selectedName = selectedInv?['name'] ?? 'Select Investor';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final result = await _openSearchDialog(
              title: loc?.selectInvestor ?? 'Select Investor',
              type: 'investor',
              items: _investors,
              currentSelectedId: _selectedInvestorId,
            );
            if (result != null && mounted) {
              setState(() => _selectedInvestorId = result['id'] as int);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: loc?.selectInvestor ?? 'Select Investor',
              prefixIcon: const Icon(Icons.handshake_outlined, size: 20),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search_rounded, size: 14, color: Color(0xFF475569)),
                        const SizedBox(width: 4),
                        Text(AppLocalizations.of(context)?.searchHint ?? 'Search', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.grey),
                  const SizedBox(width: 4),
                ],
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: Text(
              _selectedInvestorId == null
                  ? (loc?.tapToSearchSelectInvestor ?? 'Tap to search & select investor')
                  : '$selectedName (${loc?.balanceColon ?? "Balance:"} Rs ${CurrencyFormatter.format(balance)})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: _selectedInvestorId == null ? FontWeight.normal : FontWeight.w600,
                color: _selectedInvestorId == null ? Colors.grey.shade600 : const Color(0xFF0F172A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (selectedInv != null && _selectedInvestorId != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              '${loc?.investorBalanceColon ?? "Investor Balance:"} Rs ${CurrencyFormatter.format(balance)}',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF4F46E5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildExpenseFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: _expenseTitleCtrl,
                decoration: InputDecoration(
                  labelText: loc?.expenseTitle ?? 'Expense Title',
                  hintText: loc?.expenseTitleExample ?? 'e.g. Fuel, Lunch, Rent',
                  prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: (v) {
                  if (_selectedType == 'expense' && (v == null || v.trim().isEmpty)) {
                    return loc?.titleRequired ?? 'Title required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: _expenseCategory,
                decoration: InputDecoration(
                  labelText: loc?.category ?? 'Category',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                items: _expenseCategories.map((c) {
                  String label = c;
                  if (c == 'General') label = loc?.general ?? c;
                  else if (c == 'Fuel') label = loc?.fuel ?? c;
                  else if (c == 'Salary') label = loc?.salary ?? c;
                  else if (c == 'Utilities') label = loc?.utilities ?? c;
                  else if (c == 'Rent') label = loc?.rent ?? c;
                  else if (c == 'Office') label = loc?.office ?? c;
                  else if (c == 'Maintenance') label = loc?.maintenance ?? c;
                  else if (c == 'Food / Refreshment') label = loc?.foodRefreshment ?? c;
                  else if (c == 'Other') label = loc?.other ?? c;
                  return DropdownMenuItem(value: c, child: Text(label, overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (v) => setState(() => _expenseCategory = v ?? 'General'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // DESTINATION SELECTOR
  // -------------------------------------------------------------
  Widget _buildDestinationSelector() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.isCashIn ? (loc?.paymentDestinationColon ?? 'Payment Destination:') : (loc?.paymentAccountColon ?? 'Payment Account:'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              Row(
                children: [
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(loc?.cashInHand ?? 'Cash in Hand', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    avatar: Icon(
                      Icons.payments_outlined,
                      size: 16,
                      color: _paymentMode == 'cash' ? AppColors.primary : Colors.grey.shade700,
                    ),
                    selected: _paymentMode == 'cash',
                    selectedColor: AppColors.primary.withOpacity(0.15),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(
                      color: _paymentMode == 'cash' ? AppColors.primary : Colors.grey.shade300,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    onSelected: (_) => setState(() => _paymentMode = 'cash'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(loc?.bankAccount ?? 'Bank Account', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    avatar: Icon(
                      Icons.account_balance_outlined,
                      size: 16,
                      color: _paymentMode == 'bank' ? AppColors.primary : Colors.grey.shade700,
                    ),
                    selected: _paymentMode == 'bank',
                    selectedColor: AppColors.primary.withOpacity(0.15),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(
                      color: _paymentMode == 'bank' ? AppColors.primary : Colors.grey.shade300,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    onSelected: (_) => setState(() => _paymentMode = 'bank'),
                  ),
                ],
              ),
            ],
          ),

          if (_paymentMode == 'bank') ...[
            const SizedBox(height: 12),
            if (_bankAccounts.isNotEmpty) ...[
              DropdownButtonFormField<int?>(
                value: _selectedBankAccountId != null && _bankAccounts.any((b) => b['id'] == _selectedBankAccountId)
                    ? _selectedBankAccountId
                    : null,
                decoration: InputDecoration(
                  labelText: loc?.selectBankAccount ?? 'Select Bank Account',
                  prefixIcon: const Icon(Icons.account_balance, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  fillColor: Colors.white,
                  filled: true,
                ),
                items: [
                  ..._bankAccounts.map((b) {
                    final bName = b['bank_name'] ?? 'Bank';
                    final title = b['account_title'] ?? '';
                    final accNo = b['account_number'] ?? '';
                    final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
                    return DropdownMenuItem<int?>(
                      value: b['id'] as int,
                      child: Text(
                        '$bName - $title ($accNo) [Rs ${CurrencyFormatter.format(bal)}]',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(AppLocalizations.of(context)?.manualCustomBankEntry ?? 'Manual / Custom Bank Entry'),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedBankAccountId = v),
              ),
              const SizedBox(height: 10),
            ],
            if (_bankAccounts.isEmpty || _selectedBankAccountId == null) ...[
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _manualBankNameCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.bankName ?? 'Bank Name',
                        hintText: loc?.bankNameExample ?? 'e.g. Meezan, HBL',
                        prefixIcon: const Icon(Icons.account_balance_outlined, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        fillColor: Colors.white,
                        filled: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _manualAccountNoCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.accountNo ?? 'Account No',
                        hintText: loc?.accountNoExample ?? 'e.g. 0102030405',
                        prefixIcon: const Icon(Icons.tag_rounded, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        fillColor: Colors.white,
                        filled: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // DATE & NOTE
  // -------------------------------------------------------------
  Widget _buildDateAndNoteSection() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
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
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: loc?.date ?? 'Date',
                prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              child: Text(
                DateFormat('dd MMM yyyy').format(_selectedDate),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: TextFormField(
            controller: _noteCtrl,
            decoration: InputDecoration(
              labelText: loc?.noteRefOptional ?? 'Note / Ref (Optional)',
              prefixIcon: const Icon(Icons.description_outlined, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // SUBMIT BUTTON
  // -------------------------------------------------------------
  Widget _buildSubmitButton(Color primaryColor, bool isCashIn) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 1,
        ),
        onPressed: _isSaving ? null : _submit,
        child: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(isCashIn ? Icons.south_west_rounded : Icons.north_east_rounded, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    isCashIn ? (loc?.saveCashIn ?? 'Save Cash In') : (loc?.saveCashOut ?? 'Save Cash Out'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
      ),
    );
  }
}
