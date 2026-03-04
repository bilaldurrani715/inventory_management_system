import 'package:flutter/material.dart';
import '../../../../database/party_dao.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_textfield.dart';
import '../../widgets/sidebar.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

enum _PayMode { cash, bank }

/* ========================= PARTY LIST SCREEN ========================= */

class PartyListScreen extends StatefulWidget {
  const PartyListScreen({super.key});

  @override
  State<PartyListScreen> createState() => _PartyListScreenState();
}

class _PartyListScreenState extends State<PartyListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool loading = true;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> suppliers = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    customers = await PartyDao.getPartySummary(type: 'customer');
    suppliers = await PartyDao.getPartySummary(type: 'supplier');

    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final showSidebar = width >= kTabletWidth;

          return Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.parties),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : _content(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }


  Widget _content() {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Khata (Accounts)',
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Customers'),
            Tab(text: 'Suppliers'),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _table(customers, isCustomer: true),
              _table(suppliers, isCustomer: false),
            ],
          ),
        ),
      ],
    );
  }

  /* ========================= TABLE ========================= */

  Widget _table(List<Map<String, dynamic>> data,
      {required bool isCustomer}) {
    if (data.isEmpty) {
      return Center(
        child: Text(
          isCustomer ? 'No customers found' : 'No suppliers found',
        ),
      );
    }

    final Color color = isCustomer
        ? AppColors.success
        : Theme.of(context).colorScheme.error;

    return AppCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            headingRowHeight: 52,
            dataRowHeight: 56,
            columns: const [
              DataColumn(label: Text('NAME')),
              DataColumn(label: Text('TOTAL')),
              DataColumn(label: Text('PAID / RECEIVED')),
              DataColumn(label: Text('PENDING')),
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('ACTION')),
            ],
            rows: data.map((p) {
              final double total =
                  (p['total_amount'] as num?)?.toDouble() ?? 0;

              final double settled =
                  (p['settled_amount'] as num?)?.toDouble() ?? 0;

              final double pending = total - settled;

              return DataRow(cells: [
                DataCell(Text(p['name'])),

                DataCell(Text('Rs ${total.toStringAsFixed(0)}')),

                DataCell(
                  Text(
                    'Rs ${settled.toStringAsFixed(0)}',
                    style: TextStyle(color: AppColors.primary),
                  ),
                ),

                DataCell(
                  Text(
                    'Rs ${pending.abs().toStringAsFixed(0)}',
                    style: TextStyle(
                      color: pending == 0 ? Colors.grey : color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                DataCell(
                  Text(
                    pending == 0
                        ? 'Settled'
                        : isCustomer
                        ? 'To Receive'
                        : 'To Pay',
                    style: TextStyle(
                      color: pending == 0 ? Colors.grey : color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                DataCell(
                  Row(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.partyLedger,
                            arguments: p,
                          );
                        },
                        child: const Text('Ledger'),
                      ),
                      if (pending > 0)
                        ElevatedButton(
                          onPressed: () =>
                              _openSettlement(p, isCustomer),
                          child:
                          Text(isCustomer ? 'Receive' : 'Pay'),
                        ),
                    ],
                  ),
                ),
              ]);
            }).toList(),
          ),
        ),
      ),
    );
  }

  /* ========================= PAY / RECEIVE ========================= */

  Future<void> _openSettlement(
      Map<String, dynamic> party, bool isCustomer) async {
    final amountCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final accCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    String? selectedBillNo;
    double selectedBillPending = 0;


    DateTime date = DateTime.now();
    _PayMode mode = _PayMode.cash;

    final double total =
        (party['total_amount'] as num?)?.toDouble() ?? 0;

    final double settled =
        (party['settled_amount'] as num?)?.toDouble() ?? 0;

    final double pending = total - settled;
    final pendingBills = await PartyDao.getPendingBills(party['id']);


    print('---- DEBUG START ----');
    print('Party Id: ${party['id']}');
    print('Party Total: $total');
    print('Party Settled: $settled');
    print('Party Pending: $pending');

    double billSum = 0;
    for (var b in pendingBills) {
      print('Bill ${b['bill_no']} -> ${b['pending']}');
      billSum += (b['pending'] as num).toDouble();
    }
    print('Total of Bills Pending: $billSum');
    print('---- DEBUG END ----');
    await showDialog(
      context: context,
      builder: (_) => FocusScope(
        canRequestFocus: true,
        child: StatefulBuilder(
          builder: (context, setM) => AlertDialog(
            title: Text(isCustomer ? 'Receive Amount' : 'Pay Amount'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pending: Rs ${pending.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
              SizedBox(
                width: 350, // important inside dialog
                child: AppDropdown<String>(
                  value: selectedBillNo,
                  label: 'Against Bill',
                  items: pendingBills.map((b) {
                    final billPending = (b['pending'] as num).toDouble();

                    return DropdownMenuItem<String>(
                      value: b['bill_no'] as String?,
                      child: Text(
                        'Bill #${b['bill_no']}  '
                            '(Pending Rs ${billPending.toStringAsFixed(0)})',
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v == null) return;

                    final bill = pendingBills.firstWhere(
                          (b) => b['bill_no'] == v,
                    );

                    setM(() {
                      selectedBillNo = v;
                      selectedBillPending =
                          (bill['pending'] as num).toDouble();
                    });
                  },
                ),
              ),


                  const SizedBox(height: 8),
                  if (selectedBillNo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Bill Pending: Rs ${selectedBillPending.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 8),

                  AppTextField(
                    controller: amountCtrl,
                    label: 'Amount',
                    keyboardType: TextInputType.number,
                  ),


                  const SizedBox(height: 12),

                  ToggleButtons(
                    isSelected: [
                      mode == _PayMode.cash,
                      mode == _PayMode.bank
                    ],
                    onPressed: (i) =>
                        setM(() => mode = _PayMode.values[i]),
                    children: const [
                      Padding(
                          padding: EdgeInsets.all(10),
                          child: Text('Cash')),
                      Padding(
                          padding: EdgeInsets.all(10),
                          child: Text('Bank')),
                    ],
                  ),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (d != null) setM(() => date = d);
                    },
                    child: Text(
                      'Date: ${date.toIso8601String().split('T').first}',
                    ),
                  ),

                  if (mode == _PayMode.bank) ...[
                    TextField(
                      controller: bankCtrl,
                      decoration:
                      const InputDecoration(labelText: 'Bank Name'),
                    ),
                    TextField(
                      controller: accCtrl,
                      decoration:
                      const InputDecoration(labelText: 'Account No'),
                    ),
                    TextField(
                      controller: refCtrl,
                      decoration:
                      const InputDecoration(labelText: 'Reference'),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final amt = double.tryParse(amountCtrl.text) ?? 0;

                  if (selectedBillNo == null) {
                    _msg('Please select a bill');
                    return;
                  }

                  if (amt <= 0) {
                    _msg('Amount must be greater than zero');
                    return;
                  }

                  if (amt > selectedBillPending) {
                    _msg(
                      'Amount cannot exceed selected bill pending '
                          '(Rs ${selectedBillPending.toStringAsFixed(0)})',
                    );
                    return;
                  }


                  if (mode == _PayMode.bank &&
                      bankCtrl.text.trim().isEmpty) {
                    _msg('Bank name is required');
                    return;
                  }

                  await PartyDao.settleAmount(
                    partyId: party['id'],
                    amount: amt,
                    isCustomer: isCustomer,
                    paymentType:
                    mode == _PayMode.cash ? 'cash' : 'bank',
                    paymentDate: date,
                    bankName: bankCtrl.text.trim(),
                    account: accCtrl.text.trim(),
                    ref: refCtrl.text.trim(),
                    billNo: selectedBillNo!, // 🔥 THIS IS THE KEY
                  );

                  if (!mounted) return;
                  Navigator.pop(context);
                  _load();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }
}
