import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/features/products/product_dao.dart';

import '../../routes/app_routes.dart';
import '../../widgets/sidebar.dart';

/* ========================= BREAKPOINTS ========================= */

const double kTabletWidth = 900;

/* ========================= PRODUCTS SCREEN ========================= */

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Map<String, dynamic>> _allProducts = [];
  List<Map<String, dynamic>> _filteredProducts = [];

  bool loading = true;

  final TextEditingController _searchCtrl = TextEditingController();
  String _stockFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final data = await ProductDao.getProductsWithStock(
      businessId: 1
    );
    setState(() {
      _allProducts = data;
      _filteredProducts = data;
      loading = false;
    });
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase();

    setState(() {
      _filteredProducts = _allProducts.where((p) {
        final nameMatch =
        p['name'].toString().toLowerCase().contains(query);

        final stock = (p['stock'] as num).toDouble();

        bool stockMatch = true;
        if (_stockFilter == 'In Stock') {
          stockMatch = stock >= 20;
        } else if (_stockFilter == 'Low Stock') {
          stockMatch = stock > 0 && stock < 20;
        } else if (_stockFilter == 'Out of Stock') {
          stockMatch = stock <= 0;
        }

        return nameMatch && stockMatch;
      }).toList();
    });
  }

  Future<void> _editProduct(Map<String, dynamic> p) async {
    final nameCtrl =
    TextEditingController(text: (p['name'] ?? '').toString());

    final unitCtrl =
    TextEditingController(text: (p['unit'] ?? '').toString());

    final priceCtrl = TextEditingController(
      text: (p['sale_price'] ?? 0).toString(),
    );

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Product'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                const InputDecoration(labelText: 'Product Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: unitCtrl,
                decoration: const InputDecoration(labelText: 'Unit'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Sale Price',
                  prefixText: 'Rs ',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final price =
                  double.tryParse(priceCtrl.text.trim()) ?? 0;

              await ProductDao.updateProduct(
                productId: p['id'],
                name: nameCtrl.text.trim(),
                saleUnit: unitCtrl.text.trim(),
                salePrice: price,
              );

              if (!mounted) return;
              Navigator.pop(context);
              _loadProducts();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.products),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.products),

              Expanded(
                child: Column(
                  children: [
                    const _Header(),

                    /// SEARCH & FILTER (RESPONSIVE)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: _FilterBar(
                        searchController: _searchCtrl,
                        stockFilter: _stockFilter,
                        onFilterChanged: (v) {
                          _stockFilter = v;
                          _applyFilters();
                        },
                      ),
                    ),

                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.all(width < 600 ? 16 : 24),
                        child: loading
                            ? const Center(
                          child: CircularProgressIndicator(),
                        )
                            : _ProductsTable(
                          products: _filteredProducts,
                          onEdit: _editProduct,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/* ========================== HEADER ========================== */

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Products',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 4),
          Text(
            'Master product list & stock overview',
            style: TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

/* ========================== FILTER BAR ========================== */

class _FilterBar extends StatelessWidget {
  final TextEditingController searchController;
  final String stockFilter;
  final ValueChanged<String> onFilterChanged;

  const _FilterBar({
    required this.searchController,
    required this.stockFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final isSmall = constraints.maxWidth < 600;

        return isSmall
            ? Column(
          children: [
            TextField(
              controller: searchController,
              decoration: const InputDecoration(
                hintText: 'Search product...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: stockFilter,
              items: const [
                DropdownMenuItem(
                    value: 'All', child: Text('All')),
                DropdownMenuItem(
                    value: 'In Stock', child: Text('In Stock')),
                DropdownMenuItem(
                    value: 'Low Stock', child: Text('Low Stock')),
                DropdownMenuItem(
                    value: 'Out of Stock',
                    child: Text('Out of Stock')),
              ],
              onChanged: (v) => onFilterChanged(v!),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        )
            : Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                decoration: const InputDecoration(
                  hintText: 'Search product by name...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 16),
            DropdownButton<String>(
              value: stockFilter,
              items: const [
                DropdownMenuItem(
                    value: 'All', child: Text('All')),
                DropdownMenuItem(
                    value: 'In Stock', child: Text('In Stock')),
                DropdownMenuItem(
                    value: 'Low Stock', child: Text('Low Stock')),
                DropdownMenuItem(
                    value: 'Out of Stock',
                    child: Text('Out of Stock')),
              ],
              onChanged: (v) => onFilterChanged(v!),
            ),
          ],
        );
      },
    );
  }
}

/* ========================== PRODUCTS TABLE ========================== */

class _ProductsTable extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  final void Function(Map<String, dynamic>) onEdit;

  const _ProductsTable({
    required this.products,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const Center(child: Text('No products found'));
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            headingRowHeight: 52,
            dataRowHeight: 56,
            columns: const [
              DataColumn(label: Text('PRODUCT')),
              DataColumn(label: Text('UNIT')),
              DataColumn(label: Text('UNIT PRICE')),
              DataColumn(label: Text('STOCK')),
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('ACTION')),
            ],
            rows: products.map((p) {
              final stock = (p['stock'] as num).toDouble();
              final price = (p['sale_price'] as num).toDouble();

              final Color statusColor = stock <= 0
                  ? Colors.red
                  : stock < 20
                  ? Colors.orange
                  : Colors.green;

              final String statusText = stock <= 0
                  ? 'Out of Stock'
                  : stock < 20
                  ? 'Low Stock'
                  : 'In Stock';

              return DataRow(cells: [
                DataCell(Text(p['name'])),
                DataCell(Text(p['unit'])),
                DataCell(Text('Rs ${price.toStringAsFixed(0)}')),
                DataCell(Text(stock.toStringAsFixed(2))),
                DataCell(
                  _StatusBadge(text: statusText, color: statusColor),
                ),
                DataCell(
                  IconButton(
                    icon: const Icon(Icons.edit, size: 20),
                    onPressed: () => onEdit(p),
                  ),
                ),
              ]);
            }).toList(),
          ),
        ),
      ),
    );
  }
}

/* ========================== STATUS BADGE ========================== */

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusBadge({
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
