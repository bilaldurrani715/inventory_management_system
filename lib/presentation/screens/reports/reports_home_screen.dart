import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

/* ========================= REPORTS HOME SCREEN ========================= */

class ReportsHomeScreen extends StatelessWidget {
  const ReportsHomeScreen({super.key});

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
                  title: Text(
                    AppLocalizations.of(context)?.reports ?? 'Reports',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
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
                          AppLocalizations.of(context)?.reports ?? 'Reports',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 24),
                      ],

                      /// 🔥 RESPONSIVE REPORT LIST
                      Expanded(
                        child: LayoutBuilder(
                          builder: (_, c) {
                            final isMobile = c.maxWidth < 600;

                            if (isMobile) {
                              /// 📱 MOBILE: LIST VIEW
                              return ListView(children: _reportTiles(context));
                            }

                            /// 💻 TABLET / DESKTOP: GRID
                            return GridView.count(
                              crossAxisCount: c.maxWidth > 1200 ? 3 : 2,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: 2.2,
                              children: _reportTiles(context),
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
        );
      },
    );
  }

  /* ========================= REPORT TILES ========================= */

  List<Widget> _reportTiles(BuildContext context) => [
    _tile(
      context: context,
      icon: Icons.trending_up,
      title: AppLocalizations.of(context)?.salesVsPurchases ?? 'Sales vs Purchases',
      subtitle: AppLocalizations.of(context)?.businessGrowthOverview ?? 'Business growth overview',
      route: AppRoutes.salesVsPurchaseReport,
    ),
    _tile(
      context: context,
      icon: Icons.swap_vert,
      title: AppLocalizations.of(context)?.cashFlow ?? 'Cash Flow',
      subtitle: AppLocalizations.of(context)?.cashMovementSummary ?? 'Cash movement summary',
      route: AppRoutes.cashFlowReport,
    ),

    _tile(
      context: context,
      icon: Icons.balance,
      title: AppLocalizations.of(context)?.trialBalance ?? 'Trial Balance',
      subtitle: AppLocalizations.of(context)?.debitCreditVerification ?? 'Debit & credit verification',
      route: AppRoutes.trialBalanceReport,
    ),

    _tile(
      context: context,
      icon: Icons.group,
      title: AppLocalizations.of(context)?.partyLedger ?? 'Party Ledger',
      subtitle: AppLocalizations.of(context)?.customerSupplierFullHistory ?? 'Customer & Supplier full history',
      route: AppRoutes.partyStatementReport,
    ),
    
    _tile(
      context: context,
      icon: Icons.account_balance,
      title: AppLocalizations.of(context)?.bankReports ?? 'Bank Reports',
      subtitle: AppLocalizations.of(context)?.bankReportsDesc ?? 'Daily, Weekly, Monthly bank summaries',
      route: AppRoutes.bankReports,
    ),
    _tile(
      context: context,
      icon: Icons.monetization_on_outlined,
      title: AppLocalizations.of(context)?.investors ?? 'Investor Reports',
      subtitle: AppLocalizations.of(context)?.investorReportsDesc ?? 'Investment, profit, payout & product performance',
      route: AppRoutes.investorReport,
    ),
    _tile(
      context: context,
      icon: Icons.local_shipping_outlined,
      title: AppLocalizations.of(context)?.supplierBatchReport ?? 'Supplier Batch Report',
      subtitle: AppLocalizations.of(context)?.supplierBatchReportDesc ?? 'Batch-wise supplier purchases & stock',
      route: AppRoutes.supplierBatchReport,
    ),
  ];

  Widget _tile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.pushNamed(context, route),
      child: AppCard(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              height: 44,
              width: 44,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
