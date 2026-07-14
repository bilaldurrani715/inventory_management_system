import json
import os

en_file = r'lib\l10n\app_en.arb'
ur_file = r'lib\l10n\app_ur.arb'

new_keys = {
    "customQuotation": "Custom Quotation",
    "whatsapp": "WhatsApp",
    "generatePdf": "Generate PDF",
    "customerNameOptional": "Customer Name (Optional)",
    "customerWhatsappOptional": "Customer WhatsApp No. (Optional)",
    "egPhone": "e.g. +923001234567",
    "itemName": "Item Name",
    "qty": "Qty",
    "unitPrice": "Unit Price",
    "amountPrefix": "Amount: Rs ",
    "totalPrefix": "Total: Rs ",
    "addItem": "Add Item",
    "pickProduct": "Pick Product",
    "search": "Search..."
}

new_keys_ur = {
    "customQuotation": "حسب ضرورت کوٹیشن",
    "whatsapp": "واٹس ایپ",
    "generatePdf": "پی ڈی ایف بنائیں",
    "customerNameOptional": "گاہک کا نام (اختیاری)",
    "customerWhatsappOptional": "گاہک کا واٹس ایپ نمبر (اختیاری)",
    "egPhone": "مثال: 923001234567+",
    "itemName": "آئٹم کا نام",
    "qty": "مقدار",
    "unitPrice": "یونٹ قیمت",
    "amountPrefix": "رقم: Rs ",
    "totalPrefix": "کل: Rs ",
    "addItem": "آئٹم شامل کریں",
    "pickProduct": "پروڈکٹ منتخب کریں",
    "search": "تلاش کریں..."
}

with open(en_file, 'r', encoding='utf-8') as f:
    en_data = json.load(f)

for k, v in new_keys.items():
    if k not in en_data:
        en_data[k] = v

with open(en_file, 'w', encoding='utf-8') as f:
    json.dump(en_data, f, indent=2, ensure_ascii=False)


with open(ur_file, 'r', encoding='utf-8') as f:
    ur_data = json.load(f)

for k, v in new_keys_ur.items():
    if k not in ur_data:
        ur_data[k] = v

with open(ur_file, 'w', encoding='utf-8') as f:
    json.dump(ur_data, f, indent=2, ensure_ascii=False)

print("Added Quotation keys successfully!")
