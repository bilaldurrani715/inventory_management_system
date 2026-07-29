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
  /// Set to false to hide the "Najid Fancy Showroom" template.
  static const bool showNajidTemplate = true;

  /// Set to false to hide the "Khanbaz Traders (Classic Grid)" template.
  static const bool showKhanbazTemplate = false;

  /// Set to false to hide the "Hassan Enterprises (Pharma Distributor)" template.
  static const bool showHassanTemplate = false;
}
