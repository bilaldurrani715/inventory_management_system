import sys

path1 = 'lib/core/routes/app_routes.dart'
with open(path1, 'r', encoding='utf-8') as f:
    c1 = f.read()

# Replace routes map and onGenerateRoute with the new logic
old_block = """  // ==========================
  // ROUTE MAP (NO PROVIDERS)
  // ==========================
  static final Map<String, WidgetBuilder> routes = {"""

start_index = c1.find(old_block)
if start_index != -1:
    # Keep the top part up to start_index
    top_part = c1[:start_index]
    
    new_block = """  // ==========================
  // MODERN CUSTOM TRANSITION
  // ==========================
  static PageRouteBuilder _buildModernRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const curve = Curves.easeOutCubic;
        
        final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: curve),
        );
        
        final slideAnimation = Tween<Offset>(
          begin: const Offset(0.0, 0.05), // subtle slide up
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: curve));

        return FadeTransition(
          opacity: fadeAnimation,
          child: SlideTransition(
            position: slideAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }

  // ==========================
  // UNIFIED ROUTE GENERATOR
  // ==========================
  static Route<dynamic>? onGenerateRoute(
    RouteSettings settings,
    Database database,
  ) {
    Widget? page;

    switch (settings.name) {
      case login:
        page = const LoginScreen();
        break;
      case dashboard:
        page = const DashboardScreen();
        break;
      case transaction:
        page = const TransactionScreen();
        break;
      case products:
        page = const ProductsScreen();
        break;
      case parties:
        page = const PartyListScreen();
        break;
      case cashBook:
        page = const CashBookScreen();
        break;
      case reports:
        page = const ReportsHomeScreen();
        break;
      case settings:
        page = const SettingsScreen();
        break;
      case trialBalanceReport:
        page = const TrialBalanceReport();
        break;
      case salesVsPurchaseReport:
        page = const SalesVsPurchaseReportScreen();
        break;
      case cashFlowReport:
        page = const CashFlowReportScreen();
        break;
      case partyOutstandingReport:
        page = const PartyOutstandingReportScreen();
        break;
      case transactionEdit:
        page = const TransactionEditScreen();
        break;
      case directSales:
        page = const DirectSalesDashboardScreen();
        break;
      case reservedSales:
        page = const ReservedSalesScreen();
        break;
      case partyStatementReport:
        page = const PartyStatementScreen();
        break;

      // Routes with providers/args
      case expenses:
        page = ChangeNotifierProvider(
          create: (_) => ExpenseProvider(ExpenseDao(database))..load(),
          child: const ExpenseScreen(),
        );
        break;
      case partyLedger:
        page = const PartyLedgerScreen();
        break;
      case batchAudit:
        page = const BatchAuditScreen();
        break;
      case businessSettings:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = BusinessSettingsScreen(
          businessId: args['businessId'] ?? 1,
        );
        break;
      default:
        page = const LoginScreen(); // Fallback
    }

    if (page != null) {
      return _buildModernRoute(page, settings);
    }
    return null;
  }
}
"""
    c1 = top_part + new_block
    with open(path1, 'w', encoding='utf-8') as f:
        f.write(c1)
        
path2 = 'lib/main.dart'
with open(path2, 'r', encoding='utf-8') as f:
    c2 = f.read()

c2 = c2.replace("      routes: AppRoutes.routes,\n", "")

with open(path2, 'w', encoding='utf-8') as f:
    f.write(c2)

print("Updated navigation to use custom PageRouteBuilder.")
