import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/data/daos/investor_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class InvestorsScreen extends StatefulWidget {
  const InvestorsScreen({super.key});

  @override
  State<InvestorsScreen> createState() => _InvestorsScreenState();
}

class _InvestorsScreenState extends State<InvestorsScreen> {
  List<Map<String, dynamic>> _investors = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInvestors();
    CloudSyncService().syncFinishedTrigger.addListener(_loadInvestors);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadInvestors);
    super.dispose();
  }


  Future<void> _loadInvestors() async {
    setState(() => _isLoading = true);
    final businessId = await UserDao.getActiveBusinessId();
    final data = await InvestorDao.getAll(businessId);
    setState(() {
      _investors = data;
      _isLoading = false;
    });
  }

  Future<void> _addInvestor() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final balanceCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Investor'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Name',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.contacts),
                    tooltip: 'Import from Contacts',
                    onPressed: () async {
                      final contact = await ContactHelper.pickContact();
                      if (contact != null) {
                        nameCtrl.text = contact['name'] ?? '';
                        if (contact['phone']?.isNotEmpty ?? false) {
                          phoneCtrl.text = contact['phone']!;
                        }
                      }
                    },
                  ),
                ),
              ),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone (Optional)'),
              ),
              TextField(
                controller: balanceCtrl,
                decoration: const InputDecoration(labelText: 'Opening Balance (Optional)'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final businessId = await UserDao.getActiveBusinessId();
              await InvestorDao.insertInvestor(
                businessId: businessId,
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
                initialBalance: double.tryParse(balanceCtrl.text) ?? 0.0,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _loadInvestors();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 900;
        return Scaffold(
          appBar: showSidebar ? null : AppBar(
            title: const Text('Investors'),
            centerTitle: true,
            backgroundColor: Colors.white,
            foregroundColor: AppColors.primary,
            actions: [
              IconButton(
                icon: const Icon(Icons.assessment_outlined),
                tooltip: 'Investor Reports',
                onPressed: () {
                  Navigator.pushNamed(context, AppRoutes.investorReport);
                },
              ),
            ],
          ),
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.investors),
          floatingActionButton: FloatingActionButton(
            backgroundColor: AppColors.primary,
            onPressed: _addInvestor,
            child: const Icon(Icons.add, color: Colors.white),
          ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.investors),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _investors.isEmpty
                        ? const Center(child: Text('No Investors Found'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _investors.length,
                            itemBuilder: (context, i) {
                              final investor = _investors[i];
                              final bal = (investor['balance'] as num).toDouble();
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                elevation: 3,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  title: Text(
                                    investor['name'],
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                                  ),
                                  subtitle: Text(investor['phone'] ?? 'No Phone'),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text('Balance', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                          Text(
                                            'Rs. ${bal.toStringAsFixed(2)}',
                                            style: TextStyle(
                                              color: bal >= 0 ? Colors.green : Colors.red,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.assessment_outlined, color: Color(0xFF1152D4)),
                                        tooltip: 'View Report',
                                        onPressed: () {
                                          Navigator.pushNamed(
                                            context,
                                            AppRoutes.investorReport,
                                            arguments: {'investorId': investor['id']},
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => InvestorLedgerScreen(
                                          investorId: investor['id'],
                                          investorName: investor['name'],
                                        ),
                                      ),
                                    ).then((_) => _loadInvestors());
                                  },
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      }
    );
  }
}

class InvestorLedgerScreen extends StatefulWidget {
  final int investorId;
  final String investorName;

  const InvestorLedgerScreen({super.key, required this.investorId, required this.investorName});

  @override
  State<InvestorLedgerScreen> createState() => _InvestorLedgerScreenState();
}

class _InvestorLedgerScreenState extends State<InvestorLedgerScreen> {
  List<Map<String, dynamic>> _ledger = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLedger();
  }

  Future<void> _loadLedger() async {
    setState(() => _isLoading = true);
    final data = await InvestorDao.getLedger(widget.investorId);
    setState(() {
      _ledger = data;
      _isLoading = false;
    });
  }

  Future<void> _addTransaction(String type) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add $type'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              decoration: const InputDecoration(labelText: 'Amount'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (Optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              if (amt <= 0) return;
              await InvestorDao.addTransaction(
                investorId: widget.investorId,
                type: type,
                amount: amt,
                note: noteCtrl.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _loadLedger();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.investorName} Ledger'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.assessment_outlined),
            tooltip: 'Investor Report',
            onPressed: () {
              Navigator.pushNamed(
                context,
                AppRoutes.investorReport,
                arguments: {'investorId': widget.investorId},
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () => _addTransaction('DEPOSIT'),
                    child: const Text('Deposit', style: TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => _addTransaction('WITHDRAWAL'),
                    child: const Text('Withdrawal', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _ledger.isEmpty
                    ? const Center(child: Text('No Transactions Found'))
                    : ListView.builder(
                        itemCount: _ledger.length,
                        itemBuilder: (context, i) {
                          final tx = _ledger[i];
                          final type = tx['type'] as String;
                          final isPositive = type == 'DEPOSIT' || type == 'PROFIT';
                          final amt = (tx['amount'] as num).toDouble();
                          final dateStr = tx['transaction_date'] as String;
                          final date = DateTime.parse(dateStr).toLocal().toString().split(' ')[0];

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isPositive ? Colors.green.shade100 : Colors.red.shade100,
                              child: Icon(
                                isPositive ? Icons.arrow_downward : Icons.arrow_upward,
                                color: isPositive ? Colors.green : Colors.red,
                              ),
                            ),
                            title: Text(type, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('$date${tx['note'] != null && tx['note'].isNotEmpty ? ' - ${tx['note']}' : ''}'),
                            trailing: Text(
                              '${isPositive ? '+' : '-'} Rs. ${amt.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: isPositive ? Colors.green : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
