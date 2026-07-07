import sys

path1 = 'lib/services/pdf_service.dart'
with open(path1, 'r', encoding='utf-8') as f:
    c1 = f.read()

# Fix 1: Strongly type dataRows
old_data_rows_start = "final dataRows = enrichedItems.map((item) {"
new_data_rows_start = "final List<List<String>> dataRows = enrichedItems.map((item) {"
c1 = c1.replace(old_data_rows_start, new_data_rows_start)

old_return_array = "return ["
new_return_array = "return <String>["
c1 = c1.replace(old_return_array, new_return_array)

# Ensure product_name is a String
old_product_name = "item['product_name'],"
new_product_name = "item['product_name']?.toString() ?? '',"
c1 = c1.replace(old_product_name, new_product_name)

# Fix 2: Remove toList() in spread
old_spread = ")).toList(),"
new_spread = ")),"
c1 = c1.replace(old_spread, new_spread)

with open(path1, 'w', encoding='utf-8') as f:
    f.write(c1)

path2 = 'lib/presentation/screens/settings/business_settings_screen.dart'
with open(path2, 'r', encoding='utf-8') as f:
    c2 = f.read()

# Fix context synchronously warning
# It's at line 123
c2 = c2.replace("if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Custom field deleted')));",
                "if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Custom field deleted'))); }")

with open(path2, 'w', encoding='utf-8') as f:
    f.write(c2)

print("Fixed typing in pdf_service.dart and business_settings_screen.dart")
