import re
with open('d:/RND projects/StudioProjects/inventory_management_system/lib/services/pdf_service.dart', 'r', encoding='utf-8') as f:
    content = f.read()
    
# We search for the pattern that looks like the corrupted string right before textDirection: pw.TextDirection.rtl
content = re.sub(r'\"[^\"]*\"\,\s*textDirection:\s*pw\.TextDirection\.rtl\,\s*style:\s*const\s*pw\.TextStyle\(\s*fontSize:\s*10\,\s*color:\s*PdfColors\.grey800\,\s*\)', 
                 '\"??? ???? ?? ??? ???? ??? ??? ????? ???? ??? ??? ???? ?????\", textDirection: pw.TextDirection.rtl, style: pw.TextStyle(font: urduFont, fontFallback: fallbackFonts, fontSize: 10, color: PdfColors.grey800)', 
                 content)

with open('d:/RND projects/StudioProjects/inventory_management_system/lib/services/pdf_service.dart', 'w', encoding='utf-8') as f:
    f.write(content)
