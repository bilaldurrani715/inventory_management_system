import re

file_path = r'lib\presentation\screens\Cash Book\cash_book_screen.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Make sure we have the AppLocalizations import
if 'import \'package:inventory_management_system/l10n/app_localizations.dart\';' not in content:
    content = content.replace("import 'package:flutter/material.dart';", 
                              "import 'package:flutter/material.dart';\nimport 'package:inventory_management_system/l10n/app_localizations.dart';")

replacements = [
    (r"const Text\(\s*'Cash Book',\s*style: TextStyle\(fontWeight: FontWeight.bold\),\s*\)", 
     r"Text(AppLocalizations.of(context)?.cashBook ?? 'Cash Book', style: const TextStyle(fontWeight: FontWeight.bold))"),
    (r"Text\(\s*'Cash Book',\s*style: Theme\.of\(context\)\s*\.textTheme\s*\.headlineMedium\s*\?\.copyWith\(fontWeight: FontWeight.bold\),\s*\)", 
     r"Text(AppLocalizations.of(context)?.cashBook ?? 'Cash Book', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold))"),
    
    (r"text: 'Today'", r"text: AppLocalizations.of(context)?.today ?? 'Today'"),
    (r"text: 'Clear'", r"text: AppLocalizations.of(context)?.clearBtn ?? 'Clear'"),
    
    (r"label: Text\('All'\)", r"label: Text(AppLocalizations.of(context)?.all ?? 'All')"),
    (r"label: Text\('In'\)", r"label: Text(AppLocalizations.of(context)?.inWord ?? 'In')"),
    (r"label: Text\('Out'\)", r"label: Text(AppLocalizations.of(context)?.outWord ?? 'Out')"),
    
    (r"const Center\(child: Text\('No cash entries'\)\)", 
     r"Center(child: Text(AppLocalizations.of(context)?.noCashEntries ?? 'No cash entries'))"),
    
    (r"e\['transaction_type'\] \?\? 'Cash'", 
     r"e['transaction_type'] ?? (AppLocalizations.of(context)?.cashWord ?? 'Cash')"),
    
    (r"'Cash In'", r"AppLocalizations.of(context)?.cashIn ?? 'Cash In'"),
    (r"'Cash Out'", r"AppLocalizations.of(context)?.cashOut ?? 'Cash Out'"),
    (r"'Balance'", r"AppLocalizations.of(context)?.balance ?? 'Balance'")
]

for old, new in replacements:
    content = re.sub(old, new, content)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Replaced strings successfully.")
