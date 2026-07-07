import re

file_path = 'lib/services/pdf_service.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

import_statement = "import 'package:inventory_management_system/data/daos/user_dao.dart';\nimport 'package:inventory_management_system/data/daos/business_settings_dao.dart';\n"
if "business_settings_dao.dart" not in content:
    content = content.replace("import 'package:printing/printing.dart';", "import 'package:printing/printing.dart';\n" + import_statement)

# Update generateInvoicePdf
invoice_pdf_old = """  static Future<void> generateInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'],
      ),
    );"""

invoice_pdf_new = """  static Future<void> generateInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'],
      ),
    );

    final businessId = invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final prefix = settings?['invoice_prefix'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';"""

content = content.replace(invoice_pdf_old, invoice_pdf_new)
content = content.replace('pw.Text("Invoice #: ${invoice[\'bill_no\']}"),', 'pw.Text("Invoice #: $invoiceNumber"),')
content = content.replace('await _handleOutput(pdf, share, "Invoice_${invoice[\'bill_no\']}");', 'await _handleOutput(pdf, share, "Invoice_$invoiceNumber");')

# Add footer
footer_injection_old = """          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              "Total: ${invoice['total']}",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),"""

footer_injection_new = """          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              "Total: ${invoice['total']}",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),
          
          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 32),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),"""

if "PdfColors" not in content:
    content = content.replace("import 'package:pdf/widgets.dart' as pw;", "import 'package:pdf/widgets.dart' as pw;\nimport 'package:pdf/pdf.dart';")

content = content.replace(footer_injection_old, footer_injection_new)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Updated pdf_service.dart successfully")
