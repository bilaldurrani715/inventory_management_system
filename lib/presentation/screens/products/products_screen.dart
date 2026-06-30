import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';

import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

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

    // 🔥 Listen for sync completion to refresh product data
    CloudSyncService().syncFinishedTrigger.addListener(_loadProducts);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    CloudSyncService().syncFinishedTrigger.removeListener(_loadProducts);
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final businessId = await UserDao.getActiveBusinessId();
    final data = await ProductDao.getProductsWithStock(businessId: businessId);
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
        final nameMatch = p['name'].toString().toLowerCase().contains(query);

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
    final nameCtrl = TextEditingController(text: (p['name'] ?? '').toString());

    final unitCtrl = TextEditingController(text: (p['unit'] ?? '').toString());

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
              AppTextField(controller: nameCtrl, label: 'Product Name'),
              const SizedBox(height: 12),
              AppTextField(controller: unitCtrl, label: 'Unit'),

              const SizedBox(height: 12),
              AppTextField(controller: priceCtrl, label: 'Sale Price'),
              // TextField(
              //   controller: priceCtrl,
              //   keyboardType: TextInputType.number,
              //   decoration: const InputDecoration(
              //     labelText: 'Sale Price',
              //     prefixText: 'Rs ',
              //   ),
              // ),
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
              final price = double.tryParse(priceCtrl.text.trim()) ?? 0;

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

  Future<void> _showAddProductDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final salePriceCtrl = TextEditingController();

    String unit = 'KG';

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Add Product'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// PRODUCT NAME
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),

                const SizedBox(height: 12),

                /// UNIT (DISPLAY / SALE UNIT)
                DropdownButtonFormField<String>(
                  initialValue: unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: const [
                    DropdownMenuItem(value: 'KG', child: Text('KG')),
                    DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                    DropdownMenuItem(value: 'FT', child: Text('Feet')),
                    DropdownMenuItem(value: 'M', child: Text('Meter')),
                    DropdownMenuItem(value: 'TON', child: Text('Ton')),
                  ],
                  onChanged: (v) => setStateDialog(() => unit = v!),
                ),

                const SizedBox(height: 12),

                /// SALE PRICE
                TextFormField(
                  controller: salePriceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sale Price',
                    prefixText: 'Rs ',
                  ),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val < 0) {
                      return 'Enter valid price';
                    }
                    return null;
                  },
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
              child: const Text('Save'),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final businessId = await UserDao.getActiveBusinessId();

                await ProductDao.insertProduct(
                  businessId: businessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.parse(salePriceCtrl.text.trim()),
                );

                await _loadProducts();

                if (!context.mounted) return;
                Navigator.pop(context);
              },
            ),
          ],
        ),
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
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text(
                    'Products',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.products),
          bottomNavigationBar: showSidebar
              ? null
              : BottomNavigationBar(
                  currentIndex: 1,
                  type: BottomNavigationBarType.fixed,
                  selectedItemColor: AppColors.primary,
                  unselectedItemColor: Colors.grey,
                  onTap: (idx) {
                    if (idx == 0) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.dashboard,
                      );
                    }
                    if (idx == 2) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.transaction,
                      );
                    }
                    if (idx == 3) {
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.settings,
                      );
                    }
                  },
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.dashboard),
                      label: 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.inventory_2),
                      label: 'Items',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.add_box),
                      label: 'New',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.settings),
                      label: 'Settings',
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.products),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Header(onAddProduct: _showAddProductDialog),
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
                            ? const Center(child: CircularProgressIndicator())
                            : RefreshIndicator(
                                onRefresh: _loadProducts,
                                child: _ProductsListOrTable(
                                  products: _filteredProducts,
                                  onEdit: _editProduct,
                                  isMobile: width < 800,
                                ),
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
  final VoidCallback onAddProduct;
  const _Header({required this.onAddProduct});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Products',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Master product list & stock overview',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textLight,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: onAddProduct,
            icon: const Icon(Icons.add),
            label: const Text('Add Product'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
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
                  SizedBox(
                    height: 52,
                    child: AppTextField(
                      controller: searchController,
                      label: 'Search product...',
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: AppDropdown<String>(
                      value: stockFilter,
                      label: 'Stock Filter',
                      items: const [
                        DropdownMenuItem(value: 'All', child: Text('All')),
                        DropdownMenuItem(
                          value: 'In Stock',
                          child: Text('In Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Low Stock',
                          child: Text('Low Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Out of Stock',
                          child: Text('Out of Stock'),
                        ),
                      ],
                      onChanged: (v) => onFilterChanged(v!),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: searchController,
                      label: 'Search product...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 200,
                    child: AppDropdown<String>(
                      value: stockFilter,
                      label: 'Stock Filter',
                      items: const [
                        DropdownMenuItem(value: 'All', child: Text('All')),
                        DropdownMenuItem(
                          value: 'In Stock',
                          child: Text('In Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Low Stock',
                          child: Text('Low Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Out of Stock',
                          child: Text('Out of Stock'),
                        ),
                      ],
                      onChanged: (v) => onFilterChanged(v!),
                    ),
                  ),
                ],
              );
      },
    );
  }
}

/* ========================== PRODUCTS TABLE ========================== */

/* ========================== PRODUCTS LIST OR TABLE ========================== */

class _ProductsListOrTable extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  final void Function(Map<String, dynamic>) onEdit;
  final bool isMobile;

  const _ProductsListOrTable({
    required this.products,
    required this.onEdit,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return Center(
        child: Text(
          'No products found',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    if (isMobile) {
      return ListView.separated(
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = products[index];
          final stock = (p['stock'] as num).toDouble();
          final price = (p['sale_price'] as num).toDouble();

          final Color statusColor = stock <= 0
              ? Theme.of(context).colorScheme.error
              : stock < 20
              ? AppColors.warning
              : AppColors.success;

          return AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p['name'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Unit: ${p['unit']}  •  Price: Rs ${price.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: AppColors.textLight,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _StatusBadge(
                            text: stock <= 0
                                ? 'Out of Stock'
                                : (stock < 20 ? 'Low Stock' : 'In Stock'),
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Stock: ${stock.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit, color: AppColors.primary),
                  onPressed: () => onEdit(p),
                ),
              ],
            ),
          );
        },
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: AppPaginatedTable<Map<String, dynamic>>(
        columns: const [
          DataColumn(label: Text('PRODUCT')),
          DataColumn(label: Text('UNIT')),
          DataColumn(label: Text('UNIT PRICE')),
          DataColumn(label: Text('STOCK')),
          DataColumn(label: Text('STATUS')),
          DataColumn(label: Text('ACTION')),
        ],
        items: products,
        buildRow: (p) {
          final stock = (p['stock'] as num).toDouble();
          final price = (p['sale_price'] as num).toDouble();

          final Color statusColor = stock <= 0
              ? Theme.of(context).colorScheme.error
              : stock < 20
              ? AppColors.warning
              : AppColors.success;

          final String statusText = stock <= 0
              ? 'Out of Stock'
              : stock < 20
              ? 'Low Stock'
              : 'In Stock';

          return DataRow(
            cells: [
              DataCell(Text(p['name'])),
              DataCell(Text(p['unit'])),
              DataCell(Text('Rs ${price.toStringAsFixed(0)}')),
              DataCell(Text(stock.toStringAsFixed(2))),
              DataCell(_StatusBadge(text: statusText, color: statusColor)),
              DataCell(
                IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  onPressed: () => onEdit(p),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/* ========================== STATUS BADGE ========================== */

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
