import os
import re
import json
import string

def camel_case(s):
    s = re.sub(r'[^a-zA-Z0-9]', ' ', s)
    parts = s.split()
    if not parts:
        return 'unknownKey'
    return parts[0].lower() + ''.join(x.capitalize() for x in parts[1:])

directories = [
    r'lib\presentation\screens\reports',
    r'lib\presentation\screens\settings'
]

en_file = r'lib\l10n\app_en.arb'
ur_file = r'lib\l10n\app_ur.arb'

with open(en_file, 'r', encoding='utf-8') as f:
    en_data = json.load(f)

with open(ur_file, 'r', encoding='utf-8') as f:
    ur_data = json.load(f)

# Build reverse lookup for English strings
en_reverse = {v: k for k, v in en_data.items() if not k.startswith('@')}

urdu_translations = {
    "Account": "اکاؤنٹ",
    "Active Account": "فعال اکاؤنٹ",
    "Add": "شامل کریں",
    "Add Custom Field": "کسٹم فیلڈ شامل کریں",
    "Add Field": "فیلڈ شامل کریں",
    "Add Staff Member": "عملے کا ممبر شامل کریں",
    "Aggregate metrics across all your owned businesses.": "اپنے تمام کاروباروں کے میٹرکس ایک جگہ دیکھیں۔",
    "All Branches (Super Admin)": "تمام برانچز (سپر ایڈمن)",
    "Are you sure you want to log out? Your unsynced local data will be lost.": "کیا آپ واقعی لاگ آؤٹ کرنا چاہتے ہیں؟ آپ کا غیر مطابقت پذیر ڈیٹا ضائع ہو جائے گا۔",
    "Are you sure you want to remove this staff member?": "کیا آپ واقعی اس ممبر کو ہٹانا چاہتے ہیں؟",
    "Balance": "بقیہ",
    "Batch Audit": "بیچ آڈٹ",
    "Branch Admin": "برانچ ایڈمن",
    "Business Details": "کاروبار کی تفصیلات",
    "Business Information": "کاروبار کی معلومات",
    "Business Settings": "کاروبار کی سیٹنگز",
    "Business growth overview": "کاروبار کی ترقی کا جائزہ",
    "Business, security & data management": "کاروبار، سیکیورٹی اور ڈیٹا مینجمنٹ",
    "Cancel": "منسوخ کریں",
    "Cash Flow": "کیش فلو",
    "Cash movement summary": "نقد رقم کی نقل و حرکت کا خلاصہ",
    "Change Password": "پاس ورڈ تبدیل کریں",
    "Clear": "صاف کریں",
    "Close": "بند کریں",
    "Cloud Backup & Sync (Supabase)": "کلاؤڈ بیک اپ اور سنک",
    "Customer & Supplier full history": "گاہک اور سپلائر کی مکمل ہسٹری",
    "Customer & supplier balances": "گاہک اور سپلائر کے بقیہ جات",
    "Customers": "گاہک",
    "Date": "تاریخ",
    "Debit & credit verification": "ڈیبٹ اور کریڈٹ کی تصدیق",
    "Defined Fields": "مقررہ فیلڈز",
    "Developed by Jabiru Labs": "ڈویلپر: جابیرو لیبز",
    "Download PDF": "پی ڈی ایف ڈاؤنلوڈ کریں",
    "Edit Business": "کاروبار میں ترمیم کریں",
    "Edit Profile": "پروفائل میں ترمیم کریں",
    "Email": "ای میل",
    "Enable Global Tax?": "گلوبل ٹیکس فعال کریں؟",
    "English": "انگریزی",
    "Force Re-sync All": "زبردستی دوبارہ سنک کریں",
    "Force Re-sync?": "زبردستی دوبارہ سنک؟",
    "General & Invoice": "جنرل اور انوائس",
    "Gross Credit": "گراس کریڈٹ",
    "Gross Debit": "گراس ڈیبٹ",
    "Home": "ہوم",
    "If disabled, custom details will only be visible when you view or edit a product.": "اگر غیر فعال ہے، تو کسٹم تفصیلات صرف پروڈکٹ دیکھتے یا ترمیم کرتے وقت نظر آئیں گی۔",
    "Invoice PDF": "انوائس پی ڈی ایف",
    "Invoice Settings": "انوائس سیٹنگز",
    "Invoices": "انوائسز",
    "Items": "آئٹمز",
    "Language": "زبان",
    "Ledger": "کھاتہ",
    "Log Out": "لاگ آؤٹ",
    "Log Out?": "لاگ آؤٹ کریں؟",
    "Log out of your account. This will remove your local PIN and require you to login with your Email and Password next time.": "اپنے اکاؤنٹ سے لاگ آؤٹ کریں۔ اگلی بار ای میل اور پاس ورڈ درکار ہوگا۔",
    "Minimal (Clean & Simple)": "سادہ",
    "Modern (Colored & Stylish)": "جدید",
    "My Profile": "میری پروفائل",
    "My Profile & Businesses": "میری پروفائل اور کاروبار",
    "Najid Urdu (Custom RTL)": "اردو (دائیں سے بائیں)",
    "Name": "نام",
    "Net Credit": "نیٹ کریڈٹ",
    "Net Debit": "نیٹ ڈیبٹ",
    "New": "نیا",
    "No businesses found.": "کوئی کاروبار نہیں ملا۔",
    "No invoices found": "کوئی انوائس نہیں ملی",
    "No outstanding parties": "کوئی بقایا پارٹیاں نہیں ہیں",
    "No payments found": "کوئی ادائیگیاں نہیں ملیں",
    "No sales recorded from this batch yet.": "اس بیچ سے ابھی تک کوئی سیلز ریکارڈ نہیں ہوئی۔",
    "No staff members registered yet.": "ابھی تک عملے کا کوئی ممبر رجسٹرڈ نہیں ہے۔",
    "No stock available": "کوئی اسٹاک دستیاب نہیں",
    "Number": "نمبر",
    "Offline Inventory System": "آف لائن انوینٹری سسٹم",
    "Overall Account Summary": "مجموعی اکاؤنٹ کا خلاصہ",
    "Paid": "ادا شدہ",
    "Party Ledger": "پارٹی کا کھاتہ",
    "Party Outstanding": "پارٹی کے بقایا جات",
    "Party Statement": "پارٹی کا بیان",
    "Payments": "ادائیگیاں",
    "Period": "مدت",
    "Phone": "فون",
    "Preview Minimal Template": "سادہ ٹیمپلیٹ دیکھیں",
    "Preview Modern Template": "جدید ٹیمپلیٹ دیکھیں",
    "Preview Najid Urdu Template": "اردو ٹیمپلیٹ دیکھیں",
    "Preview Standard Template": "سٹینڈرڈ ٹیمپلیٹ دیکھیں",
    "Preview Thermal 80mm Template": "تھرمل ٹیمپلیٹ دیکھیں",
    "Proceed": "آگے بڑھیں",
    "Product": "پروڈکٹ",
    "Product Custom Fields": "پروڈکٹ کسٹم فیلڈز",
    "Product Settings": "پروڈکٹ سیٹنگز",
    "Protect access using a secure password.": "محفوظ پاس ورڈ کے ذریعے رسائی کی حفاظت کریں۔",
    "Qty": "مقدار",
    "Regional & Tax": "علاقائی اور ٹیکس",
    "Remove": "ہٹا دیں",
    "Remove Staff Member": "عملے کا ممبر ہٹا دیں",
    "Reports": "رپورٹس",
    "Required?": "کیا ضروری ہے؟",
    "Sales History": "سیلز کی ہسٹری",
    "Sales vs Purchases": "سیلز بمقابلہ خریداریاں",
    "Salesman": "سیلزمین",
    "Save": "محفوظ کریں",
    "Save General Settings": "جنرل سیٹنگز محفوظ کریں",
    "Security": "سیکیورٹی",
    "Security Settings": "سیکیورٹی سیٹنگز",
    "Select Period": "مدت منتخب کریں",
    "Select a party to view statement": "بیان دیکھنے کے لیے پارٹی منتخب کریں",
    "Select app language:": "ایپ کی زبان منتخب کریں:",
    "Settings": "سیٹنگز",
    "Settings saved": "سیٹنگز محفوظ ہو گئیں",
    "Share": "شیئر کریں",
    "Show Custom Fields in App Lists?": "ایپ کی فہرستوں میں کسٹم فیلڈز دکھائیں؟",
    "Staff Management": "عملے کا انتظام",
    "Standard (Classic)": "سٹینڈرڈ",
    "Stock": "اسٹاک",
    "Store Name": "اسٹور کا نام",
    "Suppliers": "سپلائرز",
    "Switch to Business": "کاروبار پر سوئچ کریں",
    "Synchronize your local data with the cloud. This allows you to backup your inventory and sync across multiple devices.": "کلاؤڈ کے ساتھ اپنا مقامی ڈیٹا سنک کریں۔",
    "Text": "ٹیکسٹ",
    "Thermal 80mm (POS)": "تھرمل 80 ملی میٹر (POS)",
    "Total": "کل",
    "Total Amount": "کل رقم",
    "Total Profit/Loss:": "کل منافع/نقصان:",
    "Total Qty Sold:": "کل مقدار بیچی گئی:",
    "Total Revenue:": "کل آمدنی:",
    "Trial Balance": "ٹرائل بیلنس",
    "Unit Price": "یونٹ کی قیمت",
    "Update Password": "پاس ورڈ اپ ڈیٹ کریں",
    "Variant": "ویرینٹ",
    "View Details": "تفصیلات دیکھیں",
    "View Profile & Businesses": "پروفائل اور کاروبار دیکھیں",
    "View your user details and a summary of all your businesses.": "اپنی صارف کی تفصیلات اور اپنے تمام کاروباروں کا خلاصہ دیکھیں۔"
}

def get_or_create_key(text):
    if text in en_reverse:
        return en_reverse[text]
    
    key = camel_case(text)
    if key in en_data and en_data[key] != text:
        # collision
        key = key + "Alt"
        
    en_data[key] = text
    ur_data[key] = urdu_translations.get(text, text)
    en_reverse[text] = key
    return key


for d in directories:
    for filename in os.listdir(d):
        if not filename.endswith('.dart'):
            continue
        path = os.path.join(d, filename)
        with open(path, 'r', encoding='utf-8') as f:
            content = f.read()

        original_content = content
        
        # We need to find Text('...') or Text("...") or label: '...' etc
        # Regex to find Text('something') without variables inside
        # Only simple strings without $ or \n
        
        def replace_text_widget(match):
            prefix = match.group(1) # e.g. "Text(" or "label: "
            q = match.group(2)      # ' or "
            text = match.group(3)
            
            if '$' in text or '\\' in text:
                return match.group(0) # skip
                
            key = get_or_create_key(text)
            
            return f"{prefix}AppLocalizations.of(context)?.{key} ?? {q}{text}{q}"

        # Match Text('...') 
        content = re.sub(r"(Text\(\s*)(['\"])([^'\"]+?)\2", replace_text_widget, content)
        
        # Match label: '...', title: '...'
        content = re.sub(r"((?:label|title|hintText|text)\s*:\s*)(['\"])([^'\"]+?)\2", replace_text_widget, content)
        
        # Add import if changed
        if content != original_content and 'import \'package:inventory_management_system/l10n/app_localizations.dart\';' not in content:
            content = content.replace("import 'package:flutter/material.dart';", 
                                      "import 'package:flutter/material.dart';\nimport 'package:inventory_management_system/l10n/app_localizations.dart';")
                                      
            # Strip const from Text(...)
            # Simple const removal
            content = content.replace("const Text(AppLocalizations", "Text(AppLocalizations")
            # Also sometimes it's const Widget(...) that wraps it, but flutter analyze will catch it.
            
        with open(path, 'w', encoding='utf-8') as f:
            f.write(content)

with open(en_file, 'w', encoding='utf-8') as f:
    json.dump(en_data, f, indent=2, ensure_ascii=False)

with open(ur_file, 'w', encoding='utf-8') as f:
    json.dump(ur_data, f, indent=2, ensure_ascii=False)

print("Automated translation applied.")
