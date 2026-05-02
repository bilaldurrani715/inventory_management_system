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
import 'package:sqflite_common/sqlite_api.dart';class AppRoutes {
  // ==========================
  // ROUTE NAMES
  // ==========================
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String parties = '/parties';
  static const String partyLedger = '/party-ledger';
  static const String cashBook = '/cash-book';
  static const String reports = '/reports';
  static const String settings = '/settings';
  static const String transaction = '/transaction';
  static const String expenses = '/expenses';
  // REPORT ROUTES
  static const String salesVsPurchaseReport = '/reports/sales-vs-purchase';
  static const String cashFlowReport = '/reports/cash-flow';
  static const String partyOutstandingReport = '/reports/party-outstanding';
  static const String trialBalanceReport = '/reports/trial-balance';
  static const transactionEdit = '/transaction-edit';
  // app_routes.dart
  static const reservedSales = '/reserved-sales';
  static const directSales = '/direct-sales';
  static const partyStatementReport = '/party-statement-screen';
  static const batchAudit = '/batch-audit';

  // ==========================
  // ROUTE MAP (NO PROVIDERS)
  // ==========================
  static final Map<String, WidgetBuilder> routes = {
    login: (_) => const LoginScreen(),
    dashboard: (_) => const DashboardScreen(),
    transaction: (_) => const TransactionScreen(),
    products: (_) => const ProductsScreen(),
    parties: (_) => const PartyListScreen(),
    cashBook: (_) => const CashBookScreen(),
    reports: (_) => const ReportsHomeScreen(),
    settings: (_) => const SettingsScreen(),
    trialBalanceReport: (_) => const TrialBalanceReport(),
    // ✅ NEW REPORT ROUTES
    salesVsPurchaseReport: (_) => const SalesVsPurchaseReportScreen(),
    cashFlowReport: (_) => const CashFlowReportScreen(),
    partyOutstandingReport: (_) => const PartyOutstandingReportScreen(),
    transactionEdit: (_) => const TransactionEditScreen(),
    directSales: (_) => const DirectSalesDashboardScreen(),
    reservedSales: (_) => const ReservedSalesScreen(),
    partyStatementReport: (_)=> const PartyStatementScreen(),

  };

  // ==========================
  // ROUTES WITH PROVIDERS / ARGS
  // ==========================
  static Route<dynamic>? onGenerateRoute(
      RouteSettings settings,
      Database database,
      ) {
    switch (settings.name) {

      case expenses:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ChangeNotifierProvider(
            create: (_) => ExpenseProvider(
              ExpenseDao(database),
            )..load(),
            child: const ExpenseScreen(),
          ),
        );

      case partyLedger:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const PartyLedgerScreen(),
        );

      case batchAudit:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const BatchAuditScreen(),
        );

      default:
        return null;
    }
  }

}
