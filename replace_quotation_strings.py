import re

file_path = r'lib\presentation\screens\quotation\quotation_screen.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Make sure we have the AppLocalizations import
if 'import \'package:inventory_management_system/l10n/app_localizations.dart\';' not in content:
    content = content.replace("import 'package:flutter/material.dart';", 
                              "import 'package:flutter/material.dart';\nimport 'package:inventory_management_system/l10n/app_localizations.dart';")

# List of replacements
replacements = [
    (r"const Text\('Custom Quotation'\)", r"Text(AppLocalizations.of(context)?.customQuotation ?? 'Custom Quotation')"),
    (r"const Text\('WhatsApp'\)", r"Text(AppLocalizations.of(context)?.whatsapp ?? 'WhatsApp')"),
    (r"const Text\('Generate PDF'\)", r"Text(AppLocalizations.of(context)?.generatePdf ?? 'Generate PDF')"),
    (r"const InputDecoration\(labelText: 'Customer Name \(Optional\)', border: OutlineInputBorder\(\)\)", r"InputDecoration(labelText: AppLocalizations.of(context)?.customerNameOptional ?? 'Customer Name (Optional)', border: const OutlineInputBorder())"),
    (r"const InputDecoration\(labelText: 'Customer WhatsApp No\. \(Optional\)', border: OutlineInputBorder\(\), hintText: 'e\.g\. \+923001234567'\)", r"InputDecoration(labelText: AppLocalizations.of(context)?.customerWhatsappOptional ?? 'Customer WhatsApp No. (Optional)', border: const OutlineInputBorder(), hintText: AppLocalizations.of(context)?.egPhone ?? 'e.g. +923001234567')"),
    (r"const InputDecoration\(labelText: 'Item Name'\)", r"InputDecoration(labelText: AppLocalizations.of(context)?.itemName ?? 'Item Name')"),
    (r"const InputDecoration\(labelText: 'Qty'\)", r"InputDecoration(labelText: AppLocalizations.of(context)?.qty ?? 'Qty')"),
    (r"const InputDecoration\(labelText: 'Unit Price'\)", r"InputDecoration(labelText: AppLocalizations.of(context)?.unitPrice ?? 'Unit Price')"),
    (r"'Rs \$\{\_currency\.format\(row\.amount\)\}'", r"'\${AppLocalizations.of(context)?.amountPrefix ?? \'Amount: Rs \'}\${_currency.format(row.amount)}'"),
    (r"'Amount: Rs \$\{\_currency\.format\(row\.amount\)\}'", r"'\${AppLocalizations.of(context)?.amountPrefix ?? \'Amount: Rs \'}\${_currency.format(row.amount)}'"),
    (r"'Total: Rs \$\{\_currency\.format\(_grandTotal\)\}'", r"'\${AppLocalizations.of(context)?.totalPrefix ?? \'Total: Rs \'}\${_currency.format(_grandTotal)}'"),
    (r"const Text\('Add Item'\)", r"Text(AppLocalizations.of(context)?.addItem ?? 'Add Item')"),
    (r"const Text\('Pick Product'\)", r"Text(AppLocalizations.of(context)?.pickProduct ?? 'Pick Product')"),
    (r"const InputDecoration\(hintText: 'Search\.\.\.', prefixIcon: Icon\(Icons\.search\)\)", r"InputDecoration(hintText: AppLocalizations.of(context)?.search ?? 'Search...', prefixIcon: const Icon(Icons.search))"),
    (r"const Text\('Cancel'\)", r"Text(AppLocalizations.of(context)?.cancel ?? 'Cancel')"),
]

for old, new in replacements:
    content = re.sub(old, new, content)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Replaced strings successfully.")
