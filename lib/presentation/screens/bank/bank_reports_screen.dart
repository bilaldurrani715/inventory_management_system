import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/bank_transaction_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';

const double kTabletWidth = 900;

class BankReportsScreen extends StatefulWidget {
  const BankReportsScreen({Key? key}) : super(key: key);

  @override
  _BankReportsScreenState createState() => _BankReportsScreenState();
}

class _BankReportsScreenState extends State<BankReportsScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  String _selectedPeriod = 'DAILY';
  bool _isLoading = true;
  double _totalDeposits = 0.0;
  double _totalWithdrawals = 0.0;
  int _businessId = 1;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _isLoading = true);
    final bid = await UserDao.getActiveBusinessId();
    if (bid != null) {
      _businessId = bid;
    }
    
    final summaries = await BankTransactionDao.getReportSummaries(
      businessId: _businessId,
      period: _selectedPeriod,
    );

    setState(() {
      _totalDeposits = summaries['deposits'] ?? 0.0;
      _totalWithdrawals = summaries['withdrawals'] ?? 0.0;
      _isLoading = false;
    });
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
                  title: Text(loc?.bankReports ?? 'Bank Reports', style: const TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.reports),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.reports),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showSidebar) ...[
                        Text(
                          'Bank Reports',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: SegmentedButton<String>(
                          segments: [
                            ButtonSegment(value: 'DAILY', label: Text(AppLocalizations.of(context)?.daily ?? 'Daily')),
                            ButtonSegment(value: 'WEEKLY', label: Text(AppLocalizations.of(context)?.weekly ?? 'Weekly')),
                            ButtonSegment(value: 'MONTHLY', label: Text(AppLocalizations.of(context)?.monthly ?? 'Monthly')),
                            ButtonSegment(value: 'YEARLY', label: Text(AppLocalizations.of(context)?.yearly ?? 'Yearly')),
                          ],
                          selected: {_selectedPeriod},
                          onSelectionChanged: (Set<String> newSelection) {
                            setState(() {
                              _selectedPeriod = newSelection.first;
                            });
                            _loadReport();
                          },
                        ),
                      ),
                      
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : ListView(
                                children: [
                                  _buildSummaryCard(
                                    title: AppLocalizations.of(context)?.totalDeposits ?? 'Total Deposits',
                                    amount: _totalDeposits,
                                    color: Colors.green,
                                    icon: Icons.arrow_downward,
                                  ),
                                  const SizedBox(height: 16),
                                  _buildSummaryCard(
                                    title: AppLocalizations.of(context)?.totalWithdrawals ?? 'Total Withdrawals',
                                    amount: _totalWithdrawals,
                                    color: Colors.red,
                                    icon: Icons.arrow_upward,
                                  ),
                                  const SizedBox(height: 16),
                                  _buildSummaryCard(
                                    title: AppLocalizations.of(context)?.netFlow ?? 'Net Flow',
                                    amount: _totalDeposits - _totalWithdrawals,
                                    color: (_totalDeposits - _totalWithdrawals) >= 0 ? Colors.blue : Colors.orange,
                                    icon: Icons.account_balance_wallet,
                                  ),
                                ],
                              ),
                      ),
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

  Widget _buildSummaryCard({
    required String title,
    required double amount,
    required Color color,
    required IconData icon,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              radius: 20,
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rs. ${CurrencyFormatter.format(amount)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
