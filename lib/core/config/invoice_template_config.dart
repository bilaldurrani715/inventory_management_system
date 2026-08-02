// ============================================================================
// INVOICE TEMPLATE VISIBILITY CONFIGURATION (MANUAL SWITCH IN CODE)
//
// You can manually set these flags to true or false to show or hide custom
// invoice templates ("Najid Fancy Showroom", "Khanbaz Traders", and "Hassan Enterprises") in the app.
//
// Set to true  -> Template is visible in Settings and can be selected.
// Set to false -> Template is hidden from Settings and falls back to Standard.
// ============================================================================

class InvoiceTemplateConfig {
  /// 🔥 Set to true to show Product Unit selection (PCS, KG, etc.) in items.
  /// 🔥 Set to false to hide Product Unit dropdowns from code/UI.
  static const bool showProductUnit = false;

  /// 🔥 Set to true to show Previous Balance & Net Balance in printed invoices.
  /// 🔥 Set to false to hide Previous Balance (shows only Current Invoice Total, Received, & Balance).
  static const bool showPreviousBalanceInInvoice = true;

  /// 🔥 Set to true to show Salesman section/name in printed invoices.
  /// 🔥 Set to false to hide Salesman from printed invoices.
  static const bool showSalesmanInInvoice = false;

  /// Set to false to hide the "Najid Fancy Showroom" template.
  static const bool showNajidTemplate = true;

  /// Set to false to hide the "Khanbaz Traders (Classic Grid)" template.
  static const bool showKhanbazTemplate = false;

  /// Set to false to hide the "Hassan Enterprises (Pharma Distributor)" template.
  static const bool showHassanTemplate = false;
}
