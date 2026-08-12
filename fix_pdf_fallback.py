import re

with open('lib/services/pdf_service.dart', 'r', encoding='utf-8') as f:
    content = f.read()

# -----------------------------------------------------------------------
# Strategy: for functions that only have `font` (Roboto) and NO urduFont,
# we add a try/catch urdu font load right before pdf.addPage, and then
# add fontFallback to the ThemeData. We do this per-function via markers.
# -----------------------------------------------------------------------

# Helper snippet to load fallback font (single-line try/catch style)
URDU_LOAD = """\
    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

"""

def add_fallback_before_addpage(func_text, font_var='font'):
    """Add fallback font load before pdf.addPage and patch ThemeData."""
    # Insert URDU_LOAD before the first pdf.addPage(
    func_text = func_text.replace(
        '    pdf.addPage(\n',
        URDU_LOAD + '    pdf.addPage(\n',
        1  # only first occurrence
    )

    # Patch `theme: pw.ThemeData.withFont(base: font)` -> add fontFallback
    func_text = re.sub(
        r'(theme:\s*pw\.ThemeData\.withFont\(base:\s*' + font_var + r'\))',
        r'theme: pw.ThemeData.withFont(base: ' + font_var + r', fontFallback: _fallbackList)',
        func_text
    )

    # Patch multiline `theme: pw.ThemeData.withFont(\n  base: font, bold: boldFont,\n)` -> add fontFallback
    func_text = re.sub(
        r'(theme:\s*pw\.ThemeData\.withFont\(\s*base:\s*' + font_var + r',\s*bold:\s*boldFont,?\s*\))',
        r'theme: pw.ThemeData.withFont(\n          base: ' + font_var + r',\n          bold: boldFont,\n          fontFallback: _fallbackList,\n        )',
        func_text
    )

    # Patch englishTtf multi-line theme
    func_text = re.sub(
        r'(theme:\s*pw\.ThemeData\.withFont\(\s*base:\s*englishTtf,\s*bold:\s*englishTtf,\s*italic:\s*englishTtf,\s*boldItalic:\s*englishTtf,?\s*\))',
        r'theme: pw.ThemeData.withFont(\n          base: englishTtf,\n          bold: englishTtf,\n          italic: englishTtf,\n          boldItalic: englishTtf,\n          fontFallback: _fallbackList,\n        )',
        func_text
    )

    return func_text


def patch_function(full_content, func_name, font_var='font'):
    """Find function boundaries and apply patch."""
    start_marker = f'  static Future<void> {func_name}('
    start_idx = full_content.find(start_marker)
    if start_idx == -1:
        print(f'WARNING: could not find {func_name}')
        return full_content

    # Find the next static Future<void> to bound this function
    next_func_idx = full_content.find('  static Future<void> ', start_idx + len(start_marker))
    if next_func_idx == -1:
        next_func_idx = len(full_content)

    func_body = full_content[start_idx:next_func_idx]

    # Skip if already has _fallbackList or _fallback
    if '_fallbackList' in func_body or '_fallback' in func_body:
        print(f'SKIP {func_name}: already patched')
        return full_content

    # Skip if already has fontFallback: in ThemeData (Hassan has fallbackFonts)
    if 'fontFallback:' in func_body:
        print(f'SKIP {func_name}: already has fontFallback')
        return full_content

    patched = add_fallback_before_addpage(func_body, font_var)
    print(f'PATCHED {func_name}')
    return full_content[:start_idx] + patched + full_content[next_func_idx:]


# Patch each template that currently has no fallback
content = patch_function(content, 'generateStandardInvoicePdf', 'font')
content = patch_function(content, 'generateModernInvoicePdf', 'font')
content = patch_function(content, 'generateMinimalInvoicePdf', 'font')
content = patch_function(content, 'generatePaymentPdf', 'font')
content = patch_function(content, 'generateFullStatementPdf', 'font')
content = patch_function(content, 'generateNajidInvoicePdf', 'englishTtf')
content = patch_function(content, 'generateThermalInvoicePdf', 'englishTtf')
content = patch_function(content, 'generateKhanbazInvoicePdf', 'font')

with open('lib/services/pdf_service.dart', 'w', encoding='utf-8') as f:
    f.write(content)

print('Done.')
