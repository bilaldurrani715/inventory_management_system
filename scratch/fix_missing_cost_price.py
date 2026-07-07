import sys

def fix_file(path, old_content, new_content):
    with open(path, 'r', encoding='utf-8') as f:
        c = f.read()
    c = c.replace(old_content, new_content)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(c)

# 1. direct_sale_form.dart
p1 = 'lib/presentation/screens/Direct Sales/direct_sale_form.dart'
old1 = """                await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.tryParse(priceCtrl.text) ?? 0,
                );"""
new1 = """                await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.tryParse(priceCtrl.text) ?? 0,
                  costPrice: 0,
                );"""
fix_file(p1, old1, new1)

# 2. transaction_screen.dart
p2 = 'lib/presentation/screens/transactions/transaction_screen.dart'
old2 = """                await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.parse(salePriceCtrl.text.trim()),
                );"""
new2 = """                await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.tryParse(salePriceCtrl.text.trim()) ?? 0,
                  costPrice: 0,
                );"""
fix_file(p2, old2, new2)

print("Fixed missing costPrice errors")
