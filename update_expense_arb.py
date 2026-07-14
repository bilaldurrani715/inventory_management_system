import json

with open('lib/l10n/app_en.arb', 'r', encoding='utf-8') as f:
    en = json.load(f)
with open('lib/l10n/app_ur.arb', 'r', encoding='utf-8') as f:
    ur = json.load(f)

new_strings = {
    'expenses': 'Expenses',
    'overview': 'Overview',
    'allTime': 'All Time',
    'today': 'Today',
    'thisWeek': 'This Week',
    'thisMonth': 'This Month',
    'custom': 'Custom',
    'totalExpense': 'Total Expense',
    'noExpensesForThisPeriod': 'No expenses for this period',
    'dateCaps': 'DATE',
    'titleCaps': 'TITLE',
    'categoryCaps': 'CATEGORY',
    'noteCaps': 'NOTE',
    'amountCaps': 'AMOUNT',
    
    'addExpense': 'Add Expense',
    'title': 'Title',
    'requiredField': 'Required',
    'amount': 'Amount',
    'enterValidAmount': 'Enter valid amount',
    'category': 'Category',
    'general': 'General',
    'fuel': 'Fuel',
    'salary': 'Salary',
    'utilities': 'Utilities',
    'office': 'Office',
    'noteOptional': 'Note (optional)',
    'cancel': 'Cancel',
    'save': 'Save'
}

new_ur_strings = {
    'expenses': 'اخراجات',
    'overview': 'جائزہ',
    'allTime': 'ہر وقت',
    'today': 'آج',
    'thisWeek': 'اس ہفتے',
    'thisMonth': 'اس مہینے',
    'custom': 'کسٹم',
    'totalExpense': 'کل خرچہ',
    'noExpensesForThisPeriod': 'اس مدت کے لیے کوئی اخراجات نہیں ہیں',
    'dateCaps': 'تاریخ',
    'titleCaps': 'عنوان',
    'categoryCaps': 'زمرہ',
    'noteCaps': 'نوٹ',
    'amountCaps': 'رقم',
    
    'addExpense': 'خرچہ شامل کریں',
    'title': 'عنوان',
    'requiredField': 'مطلوبہ',
    'amount': 'رقم',
    'enterValidAmount': 'درست رقم درج کریں',
    'category': 'زمرہ',
    'general': 'عام',
    'fuel': 'ایندھن',
    'salary': 'تنخواہ',
    'utilities': 'یوٹیلیٹیز',
    'office': 'آفس',
    'noteOptional': 'نوٹ (اختیاری)',
    'cancel': 'منسوخ کریں',
    'save': 'محفوظ کریں'
}

for k, v in new_strings.items():
    if k not in en:
        en[k] = v

for k, v in new_ur_strings.items():
    if k not in ur:
        ur[k] = v

with open('lib/l10n/app_en.arb', 'w', encoding='utf-8') as f:
    json.dump(en, f, indent=2, ensure_ascii=False)

with open('lib/l10n/app_ur.arb', 'w', encoding='utf-8') as f:
    json.dump(ur, f, indent=2, ensure_ascii=False)

print('Updated ARB files!')
