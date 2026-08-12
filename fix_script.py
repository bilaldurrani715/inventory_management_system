import sys
import re
import base64

path = 'd:/RND projects/StudioProjects/inventory_management_system/lib/services/pdf_service.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Base64 encoded string of "مال موقع پر چیک کریں بعد میں کمپنی والے زمہ دار نہیں ہونگے"
# Let's compute it:
# b'\xd9\x85\xd8\xa7\xd9\x84 \xd9\x85\xd9\x88\xd9\x82\xd8\xb9 \xd9\xbe\xd8\xb1 \xda\x86\xdb\x8c\xda\xa9 \xda\xa9\xd8\xb1\xdb\x8c\xda\xba \xd8\xa8\xd8\xb9\xd8\xaf \xd9\x85\xdb\x8c\xda\xba \xda\xa9\xd9\x85\xd9\xbe\xd9\x86\xdb\x8c \xd9\x88\xd8\xa7\xd9\x84\xdb\x92 \xd8\xb2\xd9\x85\xdb\x81 \xd8\xaf\xd8\xa7\xd8\xb1 \xd9\x86\xdb\x81\xdb\x8c\xda\xba \xdb\x81\xd9\x88\xd9\x86\xda\xaf\xdb\x92'
urdu_bytes = b'\xd9\x85\xd8\xa7\xd9\x84 \xd9\x85\xd9\x88\xd9\x82\xd8\xb9 \xd9\xbe\xd8\xb1 \xda\x86\xdb\x8c\xda\xa9 \xda\xa9\xd8\xb1\xdb\x8c\xda\xba \xd8\xa8\xd8\xb9\xd8\xaf \xd9\x85\xdb\x8c\xda\xba \xda\xa9\xd9\x85\xd9\xbe\xd9\x86\xdb\x8c \xd9\x88\xd8\xa7\xd9\x84\xdb\x92 \xd8\xb2\xd9\x85\xdb\x81 \xd8\xaf\xd8\xa7\xd8\xb1 \xd9\x86\xdb\x81\xdb\x8c\xda\xba \xdb\x81\xd9\x88\xd9\x86\xda\xaf\xdb\x92'
urdu_str = urdu_bytes.decode('utf-8')

# Find the block: child: pw.Text( ... color: PdfColors.grey800, ) )
pattern = r'child:\s*pw\.Text\(\s*\"[^\"]*\"\,\s*textDirection:\s*pw\.TextDirection\.rtl\,\s*style:\s*pw\.TextStyle\(\s*font:\s*urduFont\,\s*fontFallback:\s*fallbackFonts\s*\?\?\s*const\s*\<pw\.Font\>\[\]\,\s*fontSize:\s*10\,\s*color:\s*PdfColors\.grey800\,\s*\)\,\s*\)'

replacement = 'child: pw.Text(\n                    \"' + urdu_str + '\",\n                    textDirection: pw.TextDirection.rtl,\n                    style: pw.TextStyle(\n                      font: urduFont,\n                      fontFallback: fallbackFonts ?? const <pw.Font>[],\n                      fontSize: 10,\n                      color: PdfColors.grey800,\n                    ),\n                  )'

new_content = re.sub(pattern, replacement, content, flags=re.DOTALL)

with open(path, 'w', encoding='utf-8') as f:
    f.write(new_content)
    
if content != new_content:
    print("Replaced successfully!")
else:
    print("Pattern not found!")
