import sys

path = 'lib/presentation/screens/products/products_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# 1. Update _loadProducts
old_load = """  Future<void> _loadProducts() async {
    final businessId = await UserDao.getActiveBusinessId();
    final data = await ProductDao.getProductsWithStock(businessId: businessId);
    setState(() {
      _allProducts = data;
      _filteredProducts = data;
      loading = false;
    });
  }"""

new_load = """  Future<void> _loadProducts() async {
    final businessId = await UserDao.getActiveBusinessId();
    final data = await ProductDao.getProductsWithStock(businessId: businessId);
    
    final List<Map<String, dynamic>> modData = [];
    for (var p in data) {
      final customValues = await ProductCustomFieldsDao.getProductValues(p['id']);
      final detailsString = customValues.isNotEmpty 
          ? customValues.map((e) => '${e['name']}: ${e['value']}').join(', ')
          : '';
          
      final m = Map<String, dynamic>.from(p);
      m['custom_details'] = detailsString;
      modData.add(m);
    }

    setState(() {
      _allProducts = modData;
      _filteredProducts = modData;
      loading = false;
    });
  }"""
c = c.replace(old_load, new_load)

# 2. Update _applyFilters
old_filter = """      _filteredProducts = _allProducts.where((p) {
        final nameMatch = p['name'].toString().toLowerCase().contains(query);"""
new_filter = """      _filteredProducts = _allProducts.where((p) {
        final nameStr = (p['name'] ?? '').toString().toLowerCase();
        final customStr = (p['custom_details'] ?? '').toString().toLowerCase();
        final nameMatch = nameStr.contains(query) || customStr.contains(query);"""
c = c.replace(old_filter, new_filter)

# 3. Mobile list UI (lines around 725-731)
old_mobile = """                      Text(
                        p['name'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),"""
new_mobile = """                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p['name'],
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          if (p['custom_details'] != null && p['custom_details'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                p['custom_details'],
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ),
                        ],
                      ),"""
c = c.replace(old_mobile, new_mobile)

# 4. Desktop table UI (lines around 812)
old_desktop = """              DataCell(Text(p['name'])),"""
new_desktop = """              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(p['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (p['custom_details'] != null && p['custom_details'].toString().isNotEmpty)
                      Text(
                        p['custom_details'],
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                  ],
                ),
              ),"""
c = c.replace(old_desktop, new_desktop)

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

print("Updated products_screen.dart")
