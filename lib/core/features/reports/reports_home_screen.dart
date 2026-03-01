import 'package:flutter/material.dart';
import '../../routes/app_routes.dart';
import '../../widgets/sidebar.dart';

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
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.reports),

          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.reports),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Reports',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),

                      /// 🔥 RESPONSIVE REPORT LIST
                      Expanded(
                        child: LayoutBuilder(
                          builder: (_, c) {
                            final isMobile = c.maxWidth < 600;

                            if (isMobile) {
                              /// 📱 MOBILE: LIST VIEW
                              return ListView(
                                children: _reportTiles(context),
                              );
                            }

                            /// 💻 TABLET / DESKTOP: GRID
                            return GridView.count(
                              crossAxisCount: c.maxWidth > 1200 ? 3 : 2,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: 2.6,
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
      title: 'Sales vs Purchases',
      subtitle: 'Business growth overview',
      route: AppRoutes.salesVsPurchaseReport,
    ),
    _tile(
      context: context,
      icon: Icons.swap_vert,
      title: 'Cash Flow',
      subtitle: 'Cash movement summary',
      route: AppRoutes.cashFlowReport,
    ),

    _tile(
      context: context,
      icon: Icons.balance,
      title: 'Trial Balance',
      subtitle: 'Debit & credit verification',
      route: AppRoutes.trialBalanceReport,
    ),

    _tile(
      context: context,
      icon: Icons.group,
      title: 'Party Ledger',
      subtitle: 'Customer & Supplier full history',
      route: AppRoutes.partyStatementReport,
    ),
    // _tile(
    //   context: context,
    //   icon: Icons.group,
    //   title: 'Party Outstanding',
    //   subtitle: 'Customer & supplier balances',
    //   route: AppRoutes.partyOutstandingReport,
    // ),
  ];

  Widget _tile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
  }) {
    return InkWell(
      onTap: () => Navigator.pushNamed(context, route),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
              child: Icon(icon, color: Theme.of(context).primaryColor),
            ),
            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),

            const Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    );
  }
}
