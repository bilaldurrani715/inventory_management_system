import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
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
  Map<String, dynamic> _summary = {
    'total_investors': 0,
    'total_balance': 0.0,
    'total_deposited': 0.0,
    'total_withdrawn': 0.0,
    'total_profit': 0.0,
    'total_loss': 0.0,
    'net_profit': 0.0,
  };
  bool _isLoading = true;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadInvestors();
    CloudSyncService().syncFinishedTrigger.addListener(_loadInvestors);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadInvestors);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInvestors() async {
    setState(() => _isLoading = true);
    final businessId = await UserDao.getActiveBusinessId();
    final data = await InvestorDao.getAll(businessId);
    final summaryData = await InvestorDao.getOverallSummary(businessId);
    if (!mounted) return;
    setState(() {
      _investors = data;
      _summary = summaryData;
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> get _filteredInvestors {
    if (_searchQuery.trim().isEmpty) return _investors;
    final q = _searchQuery.toLowerCase();
    return _investors.where((i) {
      final name = (i['name'] ?? '').toString().toLowerCase();
      final phone = (i['phone'] ?? '').toString().toLowerCase();
      return name.contains(q) || phone.contains(q);
    }).toList();
  }

  Future<void> _addInvestor() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final balanceCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.person_add_rounded, color: Color(0xFF1152D4)),
            SizedBox(width: 10),
            Text('Add Investor', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Investor Name *',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
              const SizedBox(height: 14),
              TextField(
                controller: phoneCtrl,
                decoration: InputDecoration(
                  labelText: 'Phone Number (Optional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: balanceCtrl,
                decoration: InputDecoration(
                  labelText: 'Opening Capital Balance (Optional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
                ),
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
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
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
            child: const Text('Save Investor'),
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
        final width = constraints.maxWidth;
        final isMobile = width < 700;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text('Investors', style: TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF0F172A),
                  elevation: 0,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.assessment_outlined, color: Color(0xFF1152D4)),
                      tooltip: 'Investor Reports',
                      onPressed: () {
                        Navigator.pushNamed(context, AppRoutes.investorReport);
                      },
                    ),
                  ],
                ),
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.investors),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: const Color(0xFF1152D4),
            foregroundColor: Colors.white,
            onPressed: _addInvestor,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Investor', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.investors),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadInvestors,
                        child: ListView(
                          padding: EdgeInsets.all(isMobile ? 12 : 24),
                          children: [
                            // Desktop Header
                            if (showSidebar) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Investors',
                                        style: TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Track investor accounts, capital investments & profit distributions',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF1152D4),
                                          side: const BorderSide(color: Color(0xFF1152D4)),
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: () {
                                          Navigator.pushNamed(context, AppRoutes.investorReport);
                                        },
                                        icon: const Icon(Icons.assessment_outlined, size: 18),
                                        label: const Text('Investor Reports', style: TextStyle(fontWeight: FontWeight.w600)),
                                      ),
                                      const SizedBox(width: 12),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF1152D4),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          elevation: 1,
                                        ),
                                        onPressed: _addInvestor,
                                        icon: const Icon(Icons.add_rounded, size: 20),
                                        label: const Text('Add Investor', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                            ],

                            // TOP SUMMARY METRIC CARDS
                            _buildSummaryCards(isMobile),

                            const SizedBox(height: 20),

                            // SEARCH & FILTER BAR
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.02),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (v) => setState(() => _searchQuery = v),
                                decoration: InputDecoration(
                                  icon: const Icon(Icons.search, color: Colors.grey),
                                  hintText: 'Search investors by name or phone...',
                                  hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                                  border: InputBorder.none,
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear, size: 18),
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                        )
                                      : null,
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // INVESTORS LIST
                            if (_filteredInvestors.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(40),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.people_outline_rounded, size: 48, color: Colors.grey.shade400),
                                    const SizedBox(height: 12),
                                    Text(
                                      _searchQuery.isNotEmpty ? 'No investors matching "$_searchQuery"' : 'No Investors Registered',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.grey.shade700),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Add your investment partners to manage profit shares & balances.',
                                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF1152D4),
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      onPressed: _addInvestor,
                                      icon: const Icon(Icons.add, size: 18),
                                      label: const Text('Add First Investor'),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ..._filteredInvestors.map((investor) => _buildInvestorCard(context, investor)),

                            const SizedBox(height: 80),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryCards(bool isMobile) {
    final totalInvestors = (_summary['total_investors'] as num?)?.toInt() ?? _investors.length;
    final totalAmount = (_summary['total_balance'] as num?)?.toDouble() ?? 0.0;
    final totalProfit = (_summary['net_profit'] as num?)?.toDouble() ?? 0.0;

    final cards = [
      _metricCard(
        label: 'Total Investors',
        valueText: '$totalInvestors ${totalInvestors == 1 ? 'Investor' : 'Investors'}',
        subtitle: 'Registered partners',
        icon: Icons.groups_rounded,
        accentColor: const Color(0xFF4F46E5),
        bgColor: const Color(0xFFEEF2FF),
      ),
      _metricCard(
        label: 'Total Investor Amount',
        valueText: 'Rs ${CurrencyFormatter.format(totalAmount)}',
        subtitle: 'Current capital balance',
        icon: Icons.account_balance_wallet_rounded,
        accentColor: const Color(0xFF059669),
        bgColor: const Color(0xFFECFDF5),
      ),
      _metricCard(
        label: 'Total Investor Profit',
        valueText: 'Rs ${CurrencyFormatter.format(totalProfit)}',
        subtitle: 'Cumulative profit distributed',
        icon: Icons.trending_up_rounded,
        accentColor: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFF5F3FF),
      ),
    ];

    if (isMobile) {
      return Column(
        children: cards.map((c) => Padding(padding: const EdgeInsets.only(bottom: 10), child: c)).toList(),
      );
    }

    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 14),
        Expanded(child: cards[1]),
        const SizedBox(width: 14),
        Expanded(child: cards[2]),
      ],
    );
  }

  Widget _metricCard({
    required String label,
    required String valueText,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  valueText,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvestorCard(BuildContext context, Map<String, dynamic> investor) {
    final bal = (investor['balance'] as num?)?.toDouble() ?? 0.0;
    final name = investor['name']?.toString() ?? 'Unknown';
    final phone = investor['phone']?.toString().trim();
    final hasPhone = phone != null && phone.isNotEmpty;

    String initials = name.trim().isNotEmpty
        ? name.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase()
        : 'IN';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFEEF2FF),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Color(0xFF4F46E5),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Name & Phone
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.phone_outlined, size: 13, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Text(
                            hasPhone ? phone : 'No phone provided',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Balance Badge & Action Buttons
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Balance',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Rs. ${CurrencyFormatter.format(bal)}',
                          style: TextStyle(
                            color: bal >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      icon: const Icon(Icons.assessment_outlined, color: Color(0xFF1152D4), size: 22),
                      tooltip: 'View Partner Statement / Report',
                      onPressed: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.investorReport,
                          arguments: {'investorId': investor['id']},
                        );
                      },
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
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
