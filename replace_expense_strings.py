import re
import os

def process_file(filepath):
    if not os.path.exists(filepath):
        print(f'{filepath} does not exist')
        return

    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Add import if needed
    if 'app_localizations.dart' not in content:
        # insert after the first import
        content = re.sub(r'^(import .*?;)', r'\1\nimport \'package:inventory_management_system/l10n/app_localizations.dart\';', content, count=1, flags=re.MULTILINE)

    def loc(key, fallback):
        fallback_escaped = fallback.replace("'", "\\'")
        return f"(AppLocalizations.of(context)?.{key} ?? '{fallback_escaped}')"

    replacements = [
        ("'Expenses'", loc('expenses', 'Expenses')),
        ("'Overview'", loc('overview', 'Overview')),
        ("'All Time'", loc('allTime', 'All Time')),
        ("'Today'", loc('today', 'Today')),
        ("'This Week'", loc('thisWeek', 'This Week')),
        ("'This Month'", loc('thisMonth', 'This Month')),
        ("'Custom'", loc('custom', 'Custom')),
        ("'Total Expense'", loc('totalExpense', 'Total Expense')),
        ("'No expenses for this period'", loc('noExpensesForThisPeriod', 'No expenses for this period')),
        ("'DATE'", loc('dateCaps', 'DATE')),
        ("'TITLE'", loc('titleCaps', 'TITLE')),
        ("'CATEGORY'", loc('categoryCaps', 'CATEGORY')),
        ("'NOTE'", loc('noteCaps', 'NOTE')),
        ("'AMOUNT'", loc('amountCaps', 'AMOUNT')),
        
        ("'Add Expense'", loc('addExpense', 'Add Expense')),
        ("'Title'", loc('title', 'Title')),
        ("'Required'", loc('requiredField', 'Required')),
        ("'Amount'", loc('amount', 'Amount')),
        ("'Enter valid amount'", loc('enterValidAmount', 'Enter valid amount')),
        ("'Category'", loc('category', 'Category')),
        ("'General'", loc('general', 'General')),
        ("'Fuel'", loc('fuel', 'Fuel')),
        ("'Salary'", loc('salary', 'Salary')),
        ("'Utilities'", loc('utilities', 'Utilities')),
        ("'Office'", loc('office', 'Office')),
        ("'Note (optional)'", loc('noteOptional', 'Note (optional)')),
        ("'Cancel'", loc('cancel', 'Cancel')),
        ("'Save'", loc('save', 'Save'))
    ]

    for old, new in replacements:
        content = content.replace(old, new)

    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f'Processed {filepath}')

process_file('lib/presentation/screens/Expense/expense_screen.dart')
process_file('lib/presentation/widgets/components/add_expense_dialog.dart')
