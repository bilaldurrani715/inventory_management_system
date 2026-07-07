import sys

path = 'lib/core/routes/app_routes.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# Fix the shadow name issue
c = c.replace('case settings:', 'case AppRoutes.settings:')

# Fix the dead code issue
old_return = """    if (page != null) {
      return _buildModernRoute(page, settings);
    }
    return null;"""
new_return = """    return _buildModernRoute(page, settings);"""
c = c.replace(old_return, new_return)

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

print("Fixed app_routes.dart issues")
