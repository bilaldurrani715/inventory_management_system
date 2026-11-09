import 'package:inventory_management_system/presentation/screens/pos/retail_pos_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:inventory_management_system/data/daos/expense_dao.dart';
import 'package:inventory_management_system/providers/expense_provider.dart';
import 'package:inventory_management_system/presentation/screens/Direct Sales/direct_sales_dashboard_screen.dart';
import 'package:inventory_management_system/presentation/screens/Expense/expense_screen.dart';
import 'package:inventory_management_system/presentation/screens/auth/login_screen.dart';
import 'package:inventory_management_system/presentation/screens/dashboard/dashboard_screen.dart';
import 'package:inventory_management_system/presentation/screens/products/products_screen.dart';
import 'package:inventory_management_system/presentation/screens/PartyLedger/party_list_screen.dart';
import 'package:inventory_management_system/presentation/screens/PartyLedger/party_ledger_screen.dart';
import 'package:inventory_management_system/presentation/screens/investors/investors_screen.dart';
import 'package:inventory_management_system/presentation/screens/Cash Book/cash_book_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/cash_flow_report_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/party_outstanding_report_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/party_statement_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/reports_home_screen.dart';

import 'package:inventory_management_system/presentation/screens/reports/sales_vs_purchase_report_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/trial_balance_report.dart';
import 'package:inventory_management_system/presentation/screens/reserved_sales.dart';
import 'package:inventory_management_system/presentation/screens/settings/settings_screen.dart';
import 'package:inventory_management_system/presentation/screens/transaction_edit_screen.dart';
import 'package:inventory_management_system/presentation/screens/transactions/transaction_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/batch_audit_screen.dart';
import 'package:inventory_management_system/presentation/screens/settings/business_settings_screen.dart';
import 'package:inventory_management_system/presentation/screens/settings/staff_screen.dart';
import 'package:inventory_management_system/presentation/screens/quotation/quotation_screen.dart';
import 'package:inventory_management_system/presentation/screens/bank/bank_accounts_screen.dart';
import 'package:inventory_management_system/presentation/screens/bank/bank_reports_screen.dart';
import 'package:inventory_management_system/presentation/screens/salesman/salesman_list_screen.dart';
import 'package:inventory_management_system/presentation/screens/salesman/salesman_detail_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/supplier_batch_report_screen.dart';
import 'package:inventory_management_system/presentation/screens/reports/investor_report_screen.dart';
import 'package:inventory_management_system/presentation/screens/qarza/qarza_dashboard_screen.dart';
import 'package:inventory_management_system/presentation/screens/qarza/qarza_detail_screen.dart';
import 'package:sqflite_common/sqlite_api.dart';

class AppRoutes {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // ==========================
  // ROUTE NAMES
  // ==========================
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String pos = '/pos';
  static const String products = '/products';
  static const String parties = '/parties';
  static const String partyLedger = '/party-ledger';
  static const String cashBook = '/cash-book';
  static const String reports = '/reports';
  static const String bankAccounts = '/bank-accounts';
  static const String bankReports = '/bank-reports';
  static const String settings = '/settings';
  static const String transaction = '/transaction';
  static const String expenses = '/expenses';
  static const String investors = '/investors';
  static const String qarzaHome = '/qarza';
  static const String qarzaDetail = '/qarza-detail';
  // REPORT ROUTES
  static const String salesVsPurchaseReport = '/reports/sales-vs-purchase';
  static const String cashFlowReport = '/reports/cash-flow';
  static const String partyOutstandingReport = '/reports/party-outstanding';
  static const String trialBalanceReport = '/reports/trial-balance';
  static const String supplierBatchReport = '/reports/supplier-batch';
  static const String investorReport = '/reports/investor-report';

  static const transactionEdit = '/transaction-edit';
  // app_routes.dart
  static const reservedSales = '/reserved-sales';
  static const directSales = '/direct-sales';
  static const partyStatementReport = '/party-statement-screen';
  static const batchAudit = '/batch-audit';
  static const businessSettings = '/business-settings';
  static const staff = '/staff';
  static const quotation = '/quotation';
  static const salesmen = '/salesmen';
  static const salesmanDetail = '/salesman-detail';
  // ==========================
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
      case pos:
        page = const RetailPosScreen();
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
      case investors:
        page = const InvestorsScreen();
        break;
      case cashBook:
        page = const CashBookScreen();
        break;
      case reports:
        page = const ReportsHomeScreen();
        break;
      case bankAccounts:
        page = const BankAccountsScreen();
        break;
      case bankReports:
        page = const BankReportsScreen();
        break;
      case AppRoutes.settings:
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
      case investorReport:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = InvestorReportScreen(
          initialInvestorId: args['investorId'],
        );
        break;
      case AppRoutes.transactionEdit:
        return _buildModernRoute(
            const TransactionEditScreen(), settings);
      case directSales:
        page = const DirectSalesDashboardScreen();
        break;
      case reservedSales:
        page = const ReservedSalesScreen();
        break;
      case partyStatementReport:
        page = const PartyStatementScreen();
        break;
      case quotation:
        page = const QuotationScreen();
        break;
      case qarzaHome:
        page = const QarzaDashboardScreen();
        break;
      case qarzaDetail:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = QarzaDetailScreen(
          personId: args['personId'] ?? 0,
          personName: args['personName'] ?? '',
        );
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
      case staff:
        page = const StaffScreen();
        break;
      case salesmen:
        page = const SalesmanListScreen();
        break;
      case salesmanDetail:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = SalesmanDetailScreen(
          salesman: args['salesman'] ?? '',
        );
        break;
      case supplierBatchReport:
        final args = settings.arguments;
        if (args is Map<String, dynamic>) {
          page = SupplierBatchReportScreen(party: args);
        } else {
          page = const SupplierBatchReportScreen();
        }
        break;
      default:
        page = const LoginScreen(); // Fallback

    }

    return _buildModernRoute(page, settings);

  }
}
