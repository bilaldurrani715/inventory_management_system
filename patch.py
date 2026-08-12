
with open('lib/services/pdf_service.dart', 'r', encoding='utf-8') as f:
    content = f.read()

helper = '''  static Future<pw.Font?> _getFallbackFont() async {
    pw.Font? fallback;
    try {
      fallback = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'));
    } catch (_) {}
    if (fallback == null) {
      try {
        fallback = pw.Font.ttf(await rootBundle.load('assets/fonts/Noto_Nastaliq_Urdu/NotoNastaliqUrdu-VariableFont_wght.ttf'));
      } catch (_) {}
    }
    if (fallback == null) {
      try {
        fallback = await PdfGoogleFonts.notoNastaliqUrduRegular();
      } catch (_) {}
    }
    if (fallback == null) {
      try {
        fallback = await PdfGoogleFonts.notoNaskhArabicRegular();
      } catch (_) {}
    }
    return fallback;
  }
'''

import re
content = re.sub(r'(class PdfService \{\n\s*PdfService\._\(\);\n)', r'\1\n' + helper, content)

# Now, we also need to load this fallback font in generateInvoicePdf or similar, but since
# generateStandardInvoicePdf, etc. are static, let's just add inal fallbackFont = await _getFallbackFont();
# to each template and add ontFallback: fallbackFont != null ? [fallbackFont] : [] to ThemeData.withFont

def patch_template(func_name, content):
    pattern = rf'(static Future<void> {func_name}\({{.*?}}\) async {{)'
    replacement = r'\1\n    final globalFallback = await _getFallbackFont();\n'
    content = re.sub(pattern, replacement, content, flags=re.DOTALL)
    return content

for t in ['generateStandardInvoicePdf', 'generateMinimalInvoicePdf', 'generateModernInvoicePdf', 'generateThermalInvoicePdf', 'generateNajidInvoicePdf', 'generateCustomerRecoverySheet']:
    content = patch_template(t, content)

# Now find all theme: pw.ThemeData.withFont( ... ) and add fontFallback if not present
def add_fallback(match):
    original = match.group(0)
    if 'fontFallback' in original:
        return original
    
    # We use globalFallback for all templates. For Hassan and Khanbaz they already have urduFont and we patched it manually.
    # Wait, earlier we patched Khanbaz and Hassan. Let's just use globalFallback if urduFont is not present, or just leave it.
    # It's safer to just replace all 	heme: pw.ThemeData.withFont(..., boldItalic: ...) that don't have fallback
    return re.sub(r'\),$', r'  fontFallback: globalFallback != null ? [globalFallback] : [],\n      ),', original)

# content = re.sub(r'theme:\s*pw\.ThemeData\.withFont\([^)]+boldItalic:[^)]+\),', add_fallback, content)

with open('lib/services/pdf_service.dart', 'w', encoding='utf-8') as f:
    f.write(content)

