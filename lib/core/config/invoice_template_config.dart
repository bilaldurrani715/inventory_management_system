// ============================================================================
// INVOICE TEMPLATE VISIBILITY CONFIGURATION (MANUAL SWITCH IN CODE)
//
// You can manually set these flags to true or false to show or hide custom
// invoice templates ("Najid Fancy Showroom", "Khanbaz Traders", and "Hassan Enterprises") in the app.
//
// Set to true  -> Template is visible in Settings and can be selected.
// Set to false -> Template is hidden from Settings and falls back to Standard.
// ============================================================================



import '../../data/daos/business_settings_dao.dart';

class InvoiceTemplateConfig {
  /// 🔥 Show Product Unit selection (PCS, KG, etc.) in items.
  static bool showProductUnit = true;

  /// 🔥 Show Product Discount input (% / Rs) in sales items.
  static bool showProductDiscount = false;

  /// 🔥 Show Previous Balance & Net Balance in printed invoices.
  static bool showPreviousBalanceInInvoice = true;

  /// 🔥 Show Salesman section/name in printed invoices.
  static bool showSalesmanInInvoice = true;

  /// 🔥 Require a secret password to view/reveal Profit on the Dashboard.
  static bool requirePasswordForProfit = false;

  /// 🔥 Show Investors Module (Sidebar menu and investment tracking).
  static bool showInvestors = false;

  /// 🔥 Enable Role-Based Access Control & Staff Management.
  static bool enableRoleBasedAccess = false;

  static Future<void> initialize(int businessId) async {
    final features = await BusinessSettingsDao.getFeatures(businessId);
    for (final f in features) {
      final name = f['feature_name'];
      final enabled = f['enabled'] == 1;

      if (name == 'show_product_unit') {
        showProductUnit = enabled;
      } else if (name == 'show_product_discount') {
        showProductDiscount = enabled;
      } else if (name == 'show_previous_balance_in_invoice') {
        showPreviousBalanceInInvoice = enabled;
      } else if (name == 'show_salesman_in_invoice') {
        showSalesmanInInvoice = enabled;
      } else if (name == 'require_password_for_profit') {
        requirePasswordForProfit = enabled;
      } else if (name == 'show_investors') {
        showInvestors = enabled;
      } else if (name == 'enable_role_based_access') {
        enableRoleBasedAccess = enabled;
      }
    }
  }

  /// Set to false to hide all default templates (Standard, Modern, Minimal, Thermal).
  static const bool showDefaultTemplates = true;

  /// Set to false to hide the "Najid Fancy Showroom" template.
  static const bool showNajidTemplate = false;

  /// Set to false to hide the "Khanbaz Trafalseders (Classic Grid)" template.
  static const bool showKhanbazTemplate = true;

  /// Set to false to hide the "Hassan Enterprises (Pharma Distributor)" template.
  static const bool showHassanTemplate = false;

  /// Set to false to hide the "Master Auto (Sale Invoice)" template.
  static const bool showMasterAutoTemplate = false;

  /// Set to false to hide the "Sufyan and Brothers" template.
  static const bool showSufyanTemplate = false;
}
