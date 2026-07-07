import sys

path = 'lib/presentation/screens/products/products_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# Remove the incorrectly placed "// >>> INSERT POINT FOR SECRET METHOD <<<" if any
c = c.replace("// >>> INSERT POINT FOR SECRET METHOD <<<", "")

secret_method = """
  Future<void> _showSecretProductDetails(Map<String, dynamic> p) async {
    final businessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final secretPass = settings?['secret_password'] ?? '';

    if (secretPass.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set a secret password in Business Settings first.')),
      );
      return;
    }

    final passCtrl = TextEditingController();
    bool authenticated = false;

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Secret Password'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (passCtrl.text == secretPass) {
                authenticated = true;
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Incorrect password!')));
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );

    if (authenticated && mounted) {
      final customValues = await ProductCustomFieldsDao.getProductValues(p['id']);
      
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(p['name'] ?? 'Product Details'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Unit: ${p['unit']}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Text('Sale Price: Rs ${p['sale_price']}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Text('Buy Price: Rs ${p['cost_price']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red)),
                const SizedBox(height: 8),
                Text('Current Stock: ${p['stock']}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Text('Reserved Qty: ${p['reserved_qty']}', style: const TextStyle(fontSize: 16)),
                if (customValues.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                  const Text('Custom Details:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  ...customValues.map((e) => Text('${e['name']}: ${e['value']}')),
                ]
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {"""

if "_showSecretProductDetails" not in c:
    c = c.replace("  @override\n  Widget build(BuildContext context) {", secret_method)

# Fix use_build_context_synchronously in products_screen.dart:111 and 219
# Already have `if (!context.mounted) return;` at line 107. Wait, the problem is showDialog is awaited, and there's another context use?
# line 111: "builder: (_) => StatefulBuilder(" -> wait, the error says:
# "Don't use 'BuildContext's across async gaps... guarded by an unrelated 'mounted' check."
# In flutter, context.mounted is for State's context.

c = c.replace("if (!context.mounted) return;", "if (!mounted) return;")

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

# Fix business_settings_screen.dart:122:35
path2 = 'lib/presentation/screens/settings/business_settings_screen.dart'
with open(path2, 'r', encoding='utf-8') as f:
    c2 = f.read()

old_b = """                    await ProductCustomFieldsDao.addField({
                      'business_id': widget.businessId,
                      'name': nameCtrl.text,
                      'type': type,
                      'is_required': isRequired ? 1 : 0,
                      'sort_order': _customFields.length,
                    });
                    Navigator.pop(context);"""

new_b = """                    await ProductCustomFieldsDao.addField({
                      'business_id': widget.businessId,
                      'name': nameCtrl.text,
                      'type': type,
                      'is_required': isRequired ? 1 : 0,
                      'sort_order': _customFields.length,
                    });
                    if (!mounted) return;
                    Navigator.pop(context);"""

c2 = c2.replace(old_b, new_b)

with open(path2, 'w', encoding='utf-8') as f:
    f.write(c2)

print("Fixed more analyzer issues")
