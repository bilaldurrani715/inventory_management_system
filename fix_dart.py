import re

def fix_file(filepath):
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Fix the bad import
    content = content.replace("import \\'package:inventory_management_system/l10n/app_localizations.dart\\';", "import 'package:inventory_management_system/l10n/app_localizations.dart';")

    # Remove 'const' before any widget or list that now contains AppLocalizations
    # This might require a few iterations. Let's just remove 'const ' if the line contains 'AppLocalizations'
    # Actually, the const might be on the same line or previous lines.
    # We can just remove `const` before `Text(`, `InputDecoration(`, `AlertDialog(`, `Tab(`, `DataColumn(` if they contain AppLocalizations.
    
    # Let's remove 'const ' globally from lines that contain AppLocalizations
    lines = content.split('\n')
    for i in range(len(lines)):
        if 'AppLocalizations' in lines[i]:
            lines[i] = lines[i].replace('const ', '')
            
            # also if the previous line has const List or const [ or const Column, we might need to remove const.
            # a simple heuristic: remove const from the previous 5 lines if it's there.
            # but that's too aggressive.
    
    content = '\n'.join(lines)
    
    # Remove 'const ' before widgets where AppLocalizations is passed
    # e.g. `const Text((AppLocalizations...))` -> `Text((AppLocalizations...))`
    content = re.sub(r'const\s+([A-Z][a-zA-Z0-9_]*\s*\(\s*\(AppLocalizations)', r'\1', content)
    
    # Also if there's `const [` and inside there is AppLocalizations
    # This is harder to regex. I'll just remove `const` from `const [` and `const <` globally if they wrap AppLocalizations.
    # Actually, removing `const` from `const [` globally in the file is safe enough for a quick fix, flutter analyze will complain if we miss const but it's just a warning. If we have invalid const, it's an error.
    # Let's replace `const [` with `[` and `const <` with `<` ONLY around the segments.
    # Or I can run flutter analyze, parse the errors, and remove const from those specific lines!
    # Let's do that. It's much smarter.
    
    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)

fix_file('lib/presentation/screens/transactions/transaction_screen.dart')
fix_file('lib/presentation/screens/transaction_edit_screen.dart')
