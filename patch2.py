
import re

with open('lib/services/pdf_service.dart', 'r', encoding='utf-8') as f:
    content = f.read()

# Replace ThemeData.withFont without fontFallback with fontFallback: globalFallback != null ? [globalFallback] : []
# We will do this carefully for lines matching base: font, bold: font, italic: font, boldItalic: font
# Or base: englishTtf, bold: englishTtf, italic: englishTtf, boldItalic: englishTtf

# Standard, Minimal, Modern, CustomerRecovery
content = re.sub(
    r'theme:\s*pw\.ThemeData\.withFont\(\s*base:\s*font,\s*bold:\s*font,\s*italic:\s*font,\s*boldItalic:\s*font,?\s*\),',
    r'theme: pw.ThemeData.withFont(\n        base: font,\n        bold: font,\n        italic: font,\n        boldItalic: font,\n        fontFallback: globalFallback != null ? [globalFallback] : [],\n      ),',
    content
)

# Najid, Thermal
content = re.sub(
    r'theme:\s*pw\.ThemeData\.withFont\(\s*base:\s*englishTtf,\s*bold:\s*englishTtf,\s*italic:\s*englishTtf,\s*boldItalic:\s*englishTtf,?\s*\),',
    r'theme: pw.ThemeData.withFont(\n        base: englishTtf,\n        bold: englishTtf,\n        italic: englishTtf,\n        boldItalic: englishTtf,\n        fontFallback: globalFallback != null ? [globalFallback] : [],\n      ),',
    content
)

# Thermal 80mm has another one
content = re.sub(
    r'theme:\s*pw\.ThemeData\.withFont\(\s*base:\s*font,\s*bold:\s*boldFont,\s*italic:\s*font,\s*boldItalic:\s*boldFont,?\s*\),',
    r'theme: pw.ThemeData.withFont(\n        base: font,\n        bold: boldFont,\n        italic: font,\n        boldItalic: boldFont,\n        fontFallback: globalFallback != null ? [globalFallback] : [],\n      ),',
    content
)

with open('lib/services/pdf_service.dart', 'w', encoding='utf-8') as f:
    f.write(content)

