import sys

path = 'lib/presentation/screens/settings/business_settings_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# Update initial _template string
c = c.replace("String _template = 'classic';", "String _template = 'Standard';")
c = c.replace("_template = settings['invoice_template'] ?? 'classic';", "_template = settings['invoice_template'] ?? 'Standard';")

# Update dropdown values
old_dropdown = """        DropdownButtonFormField<String>(
          initialValue: _template,
          items: const [
            DropdownMenuItem(value: 'classic', child: Text('Classic A4')),
            DropdownMenuItem(value: 'modern', child: Text('Modern A4')),
            DropdownMenuItem(value: 'thermal_80mm', child: Text('Thermal 80mm (POS)')),
          ],
          onChanged: (val) => setState(() => _template = val!),
          decoration: const InputDecoration(labelText: 'Invoice Template', border: OutlineInputBorder()),
        ),"""
new_dropdown = """        DropdownButtonFormField<String>(
          initialValue: _template,
          items: const [
            DropdownMenuItem(value: 'Standard', child: Text('Standard (Classic)')),
            DropdownMenuItem(value: 'Modern', child: Text('Modern (Colored & Stylish)')),
            DropdownMenuItem(value: 'Minimal', child: Text('Minimal (Clean & Simple)')),
            DropdownMenuItem(value: 'Thermal 80mm', child: Text('Thermal 80mm (POS)')),
          ],
          onChanged: (val) => setState(() => _template = val!),
          decoration: const InputDecoration(labelText: 'Invoice Template', border: OutlineInputBorder()),
        ),"""
c = c.replace(old_dropdown, new_dropdown)

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

print("Updated business_settings_screen.dart dropdown")
