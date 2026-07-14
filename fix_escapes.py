import re

file_path = r'lib\presentation\screens\quotation\quotation_screen.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

content = content.replace(r"\${AppLocalizations", r"${AppLocalizations")
content = content.replace(r"\${_currency", r"${_currency")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Fixed escaped dollar signs successfully.")
