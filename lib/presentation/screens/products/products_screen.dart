import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/data/daos/product_custom_fields_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';

import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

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
    if (mounted) setState(() => loading = true);
    final businessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    _showCustomDetails = (settings?['show_custom_details'] ?? 1) == 1;
    final data = await ProductDao.getProductsWithStock(businessId: businessId);

    final List<Map<String, dynamic>> modData = [];
    for (var p in data) {
      final customValues = await ProductCustomFieldsDao.getProductValues(
        p['id'],
      );
      final detailsString = customValues.isNotEmpty
          ? customValues.map((e) => '${e['name']}: ${e['value']}').join(', ')
          : '';

      final m = Map<String, dynamic>.from(p);
      m['custom_details'] = detailsString;
      modData.add(m);
    }

    if (!mounted) return;
    setState(() {
      _allProducts = modData;
      _filteredProducts = modData;
      loading = false;
    });
  }

  bool _showCustomDetails = true;

  void _applyFilters() {
    if (!mounted) return;
    
    final query = _searchCtrl.text.toLowerCase();

    setState(() {
      _filteredProducts = _allProducts.where((p) {
        final nameStr = (p['name'] ?? '').toString().toLowerCase();
        final customStr = (p['custom_details'] ?? '').toString().toLowerCase();
        final nameMatch = nameStr.contains(query) || customStr.contains(query);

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

  Future<void> _deleteProduct(Map<String, dynamic> p) async {
    final loc = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Are you sure you want to delete ${p['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final success = await ProductDao.deleteProduct(p['id'] as int);
    if (!success) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Cannot delete product. It has stock or sale history.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } else {
      _loadProducts();
    }
  }

  Future<void> _editProduct(Map<String, dynamic> p) async {
    final nameCtrl = TextEditingController(text: (p['name'] ?? '').toString());
    final unitCtrl = TextEditingController(text: (p['unit'] ?? '').toString());
    final priceCtrl = TextEditingController(
      text: (p['sale_price'] ?? 0).toString(),
    );
    final buyPriceCtrl = TextEditingController(
      text: (p['cost_price'] ?? 0).toString(),
    );

    bool isSubUnitEnabled = p['is_sub_unit_enabled'] == 1;
    bool isManufactured = (p['is_manufactured'] as num?)?.toInt() == 1;
    final subUnitCtrl = TextEditingController(
      text: p['sub_unit']?.toString() ?? 'Bottle',
    );
    final convRateCtrl = TextEditingController(
      text: p['conversion_rate']?.toString() ?? '12',
    );

    final formKey = GlobalKey<FormState>();

    final businessId = await UserDao.getActiveBusinessId();
    final fields = await ProductCustomFieldsDao.getFields(businessId);
    final existingValues = await ProductCustomFieldsDao.getProductValues(
      p['id'],
    );

    final Map<int, TextEditingController> customCtrls = {};
    for (var f in fields) {
      final fId = f['id'] as int;
      final match = existingValues
          .where((val) => val['field_id'] == fId)
          .toList();
      final initVal = match.isNotEmpty ? match.first['value'].toString() : '';
      customCtrls[fId] = TextEditingController(text: initVal);
    }

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final loc = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(loc?.editProduct ?? 'Edit Product'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.productName ?? 'Product Name',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? (loc?.required ?? 'Required')
                          : null,
                    ),
                    if (InvoiceTemplateConfig.showProductUnit) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: ['KG', 'PCS', 'FT', 'M', 'TON', 'SET', 'CTN', 'DOZ', 'Box', 'Pack', 'Gram', 'Bottle', 'ML', 'Liter', 'Inch', 'NONE'].contains(unitCtrl.text) ? unitCtrl.text : 'PCS',
                        decoration: InputDecoration(
                          labelText: loc?.unit ?? 'Base Unit',
                          border: const OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'KG', child: Text('KG')),
                          DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                          DropdownMenuItem(value: 'FT', child: Text('Feet')),
                          DropdownMenuItem(value: 'M', child: Text('Meter')),
                          DropdownMenuItem(value: 'TON', child: Text('Ton')),
                          DropdownMenuItem(value: 'SET', child: Text('Set')),
                          DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                          DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                          DropdownMenuItem(value: 'Box', child: Text('Box')),
                          DropdownMenuItem(value: 'Pack', child: Text('Pack')),
                          DropdownMenuItem(value: 'Gram', child: Text('Gram')),
                          DropdownMenuItem(value: 'Bottle', child: Text('Bottle')),
                          DropdownMenuItem(value: 'ML', child: Text('ML')),
                          DropdownMenuItem(value: 'Liter', child: Text('Liter')),
                          DropdownMenuItem(value: 'Inch', child: Text('Inch')),
                          DropdownMenuItem(value: 'NONE', child: Text('NONE')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            unitCtrl.text = v;
                            setStateDialog(() {});
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: priceCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.salePrice ?? 'Sale Price',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final val = double.tryParse(v ?? '');
                        if (val == null || val < 0) {
                          return loc?.enterValidPrice ?? 'Enter valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('Self-Manufactured (In-House)'),
                      subtitle: const Text('Enable to add production batches directly in Products screen'),
                      value: isManufactured,
                      onChanged: (v) =>
                          setStateDialog(() => isManufactured = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      title: const Text('Enable Sub-Unit (e.g. Retail Box/Bottle)'),
                      value: isSubUnitEnabled,
                      onChanged: (v) =>
                          setStateDialog(() => isSubUnitEnabled = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    if (isSubUnitEnabled) ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: ['KG', 'PCS', 'FT', 'M', 'TON', 'SET', 'CTN', 'DOZ', 'Box', 'Pack', 'Gram', 'Bottle', 'ML', 'Liter', 'Inch'].contains(subUnitCtrl.text) ? subUnitCtrl.text : 'Bottle',
                              decoration: const InputDecoration(labelText: 'Sub Unit', border: OutlineInputBorder()),
                              items: const [
                                DropdownMenuItem(value: 'KG', child: Text('KG')),
                                DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                                DropdownMenuItem(value: 'FT', child: Text('Feet')),
                                DropdownMenuItem(value: 'M', child: Text('Meter')),
                                DropdownMenuItem(value: 'TON', child: Text('Ton')),
                                DropdownMenuItem(value: 'SET', child: Text('Set')),
                                DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                                DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                                DropdownMenuItem(value: 'Box', child: Text('Box')),
                                DropdownMenuItem(value: 'Pack', child: Text('Pack')),
                                DropdownMenuItem(value: 'Gram', child: Text('Gram')),
                                DropdownMenuItem(value: 'Bottle', child: Text('Bottle')),
                                DropdownMenuItem(value: 'ML', child: Text('ML')),
                                DropdownMenuItem(value: 'Liter', child: Text('Liter')),
                                DropdownMenuItem(value: 'Inch', child: Text('Inch')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  subUnitCtrl.text = v;
                                  setStateDialog(() {});
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: convRateCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Conversion Rate',
                                hintText: 'How many in 1 Base Unit?',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (v) {
                                final val = double.tryParse(v ?? '');
                                if (val == null || val <= 0) {
                                  return 'Invalid rate';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'If enabled, inventory can be sold in \'${unitCtrl.text}\' or \'${subUnitCtrl.text}\'. 1 ${unitCtrl.text} = ${convRateCtrl.text} ${subUnitCtrl.text}.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: buyPriceCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.buyPrice ?? 'Buy / Mfg Cost Price',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final val = double.tryParse(v ?? '');
                        if (val == null || val < 0) {
                          return loc?.enterValidPrice ?? 'Enter valid price';
                        }
                        return null;
                      },
                    ),
                    if (fields.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                    ...fields.map((f) {
                      final fId = f['id'] as int;
                      final isReq = f['is_required'] == 1;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: customCtrls[fId],
                          decoration: InputDecoration(
                            labelText: f['name'] + (isReq ? ' *' : ''),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              isReq && (v == null || v.trim().isEmpty)
                              ? (loc?.required ?? 'Required')
                              : null,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
                  final buyPrice =
                      double.tryParse(buyPriceCtrl.text.trim()) ?? 0;

                  await ProductDao.updateProduct(
                    productId: p['id'],
                    name: nameCtrl.text.trim(),
                    saleUnit: unitCtrl.text.trim(),
                    salePrice: price,
                    costPrice: buyPrice,
                    isSubUnitEnabled: isSubUnitEnabled,
                    subUnit: isSubUnitEnabled ? subUnitCtrl.text.trim() : null,
                    conversionRate: isSubUnitEnabled
                        ? (double.tryParse(convRateCtrl.text.trim()) ?? 1.0)
                        : 1.0,
                    isManufactured: isManufactured,
                  );

                  final customValues = customCtrls.entries
                      .map((e) => {'field_id': e.key, 'value': e.value.text})
                      .toList();
                  await ProductCustomFieldsDao.saveProductValues(
                    p['id'],
                    customValues,
                  );

                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _loadProducts();
                },
                child: Text(loc?.save ?? 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddProductDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final salePriceCtrl = TextEditingController();
    final buyPriceCtrl = TextEditingController();
    final openingStockCtrl = TextEditingController(text: '0');
    String unit = 'PCS';
    bool isSubUnitEnabled = false;
    bool isManufactured = false;
    final subUnitCtrl = TextEditingController(text: 'Bottle');
    final convRateCtrl = TextEditingController(text: '12');

    final businessId = await UserDao.getActiveBusinessId();
    final fields = await ProductCustomFieldsDao.getFields(businessId);
    final Map<int, TextEditingController> customCtrls = {};
    for (var f in fields) {
      customCtrls[f['id'] as int] = TextEditingController();
    }

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final loc = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(loc?.addProduct ?? 'Add Product'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.productName ?? 'Product Name',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? (loc?.required ?? 'Required')
                          : null,
                    ),
                    if (InvoiceTemplateConfig.showProductUnit) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: unit,
                        decoration: InputDecoration(
                          labelText: loc?.unit ?? 'Unit',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'KG', child: Text('KG')),
                          DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                          DropdownMenuItem(value: 'FT', child: Text('Feet')),
                          DropdownMenuItem(value: 'M', child: Text('Meter')),
                          DropdownMenuItem(value: 'TON', child: Text('Ton')),
                          DropdownMenuItem(value: 'SET', child: Text('Set')),
                          DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                          DropdownMenuItem(
                            value: 'DOZ',
                            child: Text('Dozzen(12)'),
                          ),
                          DropdownMenuItem(value: 'Box', child: Text('Box')),
                          DropdownMenuItem(value: 'Pack', child: Text('Pack')),
                          DropdownMenuItem(value: 'Gram', child: Text('Gram')),
                          DropdownMenuItem(
                            value: 'Bottle',
                            child: Text('Bottle'),
                          ),
                          DropdownMenuItem(value: 'ML', child: Text('ML')),
                          DropdownMenuItem(
                            value: 'Liter',
                            child: Text('Liter'),
                          ),
                          DropdownMenuItem(value: 'Inch', child: Text('Inch')),
                          DropdownMenuItem(value: 'NONE', child: Text('NONE')),
                        ],
                        onChanged: (v) => setStateDialog(() => unit = v!),
                      ),
                    ],

                    const SizedBox(height: 12),
                    TextFormField(
                      controller: buyPriceCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.buyPrice ?? 'Buy / Mfg Cost Price',
                        prefixText: 'Rs ',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final val = double.tryParse(v ?? '');
                        if (val == null || val < 0) {
                          return loc?.enterValidPrice ?? 'Enter valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: salePriceCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.salePrice ?? 'Sale Price',
                        prefixText: 'Rs ',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final val = double.tryParse(v ?? '');
                        if (val == null || val < 0) {
                          return loc?.enterValidPrice ?? 'Enter valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('Self-Manufactured (In-House)'),
                      subtitle: const Text('Enable to add production batches directly in Products screen'),
                      value: isManufactured,
                      onChanged: (v) =>
                          setStateDialog(() => isManufactured = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    if (isManufactured) ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: openingStockCtrl,
                        decoration: InputDecoration(
                          labelText: 'Opening Stock / Initial Qty ($unit)',
                          hintText: 'Initial manufactured qty in stock',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.inventory_2),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final val = double.tryParse(v);
                          if (val == null || val < 0) {
                            return 'Enter valid quantity';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: Text('Enable Sub-Unit (e.g. Retail Box/Bottle)'),
                      value: isSubUnitEnabled,
                      onChanged: (v) =>
                          setStateDialog(() => isSubUnitEnabled = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    if (isSubUnitEnabled) ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: ['KG', 'PCS', 'FT', 'M', 'TON', 'SET', 'CTN', 'DOZ', 'Box', 'Pack', 'Gram', 'Bottle', 'ML', 'Liter', 'Inch'].contains(subUnitCtrl.text) ? subUnitCtrl.text : 'Bottle',
                              decoration: const InputDecoration(labelText: 'Sub Unit', border: OutlineInputBorder()),
                              items: const [
                                DropdownMenuItem(value: 'KG', child: Text('KG')),
                                DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                                DropdownMenuItem(value: 'FT', child: Text('Feet')),
                                DropdownMenuItem(value: 'M', child: Text('Meter')),
                                DropdownMenuItem(value: 'TON', child: Text('Ton')),
                                DropdownMenuItem(value: 'SET', child: Text('Set')),
                                DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                                DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                                DropdownMenuItem(value: 'Box', child: Text('Box')),
                                DropdownMenuItem(value: 'Pack', child: Text('Pack')),
                                DropdownMenuItem(value: 'Gram', child: Text('Gram')),
                                DropdownMenuItem(value: 'Bottle', child: Text('Bottle')),
                                DropdownMenuItem(value: 'ML', child: Text('ML')),
                                DropdownMenuItem(value: 'Liter', child: Text('Liter')),
                                DropdownMenuItem(value: 'Inch', child: Text('Inch')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  subUnitCtrl.text = v;
                                  setStateDialog(() {});
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: convRateCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Conversion Rate',
                                hintText: 'How many in 1 Base Unit?',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (v) {
                                final val = double.tryParse(v ?? '');
                                if (val == null || val <= 0) {
                                  return 'Invalid rate';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'If enabled, inventory can be sold in \'${unit}\' or \'${subUnitCtrl.text}\'. 1 $unit = ${convRateCtrl.text} ${subUnitCtrl.text}.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                    if (fields.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                    ...fields.map((f) {
                      final fId = f['id'] as int;
                      final isReq = f['is_required'] == 1;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: customCtrls[fId],
                          decoration: InputDecoration(
                            labelText: f['name'] + (isReq ? ' *' : ''),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              isReq && (v == null || v.trim().isEmpty)
                              ? (loc?.required ?? 'Required')
                              : null,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                child: Text(loc?.save ?? 'Save'),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;

                  final productId = await ProductDao.insertProduct(
                    businessId: businessId,
                    name: nameCtrl.text.trim(),
                    saleUnit: unit,
                    salePrice: double.tryParse(salePriceCtrl.text.trim()) ?? 0,
                    costPrice: double.tryParse(buyPriceCtrl.text.trim()) ?? 0,
                    isSubUnitEnabled: isSubUnitEnabled,
                    subUnit: isSubUnitEnabled ? subUnitCtrl.text.trim() : null,
                    conversionRate: isSubUnitEnabled
                        ? (double.tryParse(convRateCtrl.text.trim()) ?? 1.0)
                        : 1.0,
                    openingStock: isManufactured
                        ? (double.tryParse(openingStockCtrl.text.trim()) ?? 0.0)
                        : 0.0,
                    isManufactured: isManufactured,
                  );

                  final customValues = customCtrls.entries
                      .map((e) => {'field_id': e.key, 'value': e.value.text})
                      .toList();
                  await ProductCustomFieldsDao.saveProductValues(
                    productId,
                    customValues,
                  );

                  await _loadProducts();
                  if (!context.mounted) return;
                  Navigator.pop(context);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddStockDialog(Map<String, dynamic> p) async {
    final formKey = GlobalKey<FormState>();
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController(
      text: (p['cost_price'] as num?)?.toString() ?? '0',
    );
    final noteCtrl = TextEditingController();
    final unit = p['unit'] ?? 'PCS';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.add_box, color: Colors.green),
            SizedBox(width: 8),
            Text('Add Production / Stock'),
          ],
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p['name'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  'Current Stock: ${p['stock']} $unit',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const Divider(height: 20),
                TextFormField(
                  controller: qtyCtrl,
                  decoration: InputDecoration(
                    labelText: 'Quantity to Add ($unit) *',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.inventory_2),
                  ),
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val <= 0) {
                      return 'Enter valid quantity (> 0)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: costCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mfg / Cost Price per Unit',
                    prefixText: 'Rs ',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val < 0) {
                      return 'Enter valid cost price';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Batch / Note (Optional)',
                    hintText: 'e.g. Batch 2 / Production today',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
              final cost = double.tryParse(costCtrl.text.trim()) ?? 0;
              final businessId = await UserDao.getActiveBusinessId();

              await StockBatchDao.addProductionStock(
                businessId: businessId,
                productId: p['id'] as int,
                quantity: qty,
                costPrice: cost,
                note: noteCtrl.text.trim(),
              );

              if (ctx.mounted) Navigator.pop(ctx);
              await _loadProducts();

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Added $qty $unit to ${p['name']} stock!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Add Stock', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _showSecretProductDetails(Map<String, dynamic> p) async {
    final businessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final secretPass = settings?['secret_password'] ?? '';

    if (secretPass.isEmpty) {
      if (!mounted) return;
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc?.setSecretPassFirst ??
                'Please set a secret password in Business Settings first.',
          ),
        ),
      );
      return;
    }

    final passCtrl = TextEditingController();
    bool authenticated = false;

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) {
        final loc = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(loc?.enterSecretPass ?? 'Enter Secret Password'),
          content: TextField(
            controller: passCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: loc?.password ?? 'Password',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(loc?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (passCtrl.text == secretPass) {
                  authenticated = true;
                  Navigator.pop(context);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        loc?.incorrectPass ?? 'Incorrect password!',
                      ),
                    ),
                  );
                }
              },
              child: Text(loc?.verify ?? 'Verify'),
            ),
          ],
        );
      },
    );

    if (authenticated && mounted) {
      final customValues = await ProductCustomFieldsDao.getProductValues(
        p['id'],
      );

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) {
          final loc = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(
              p['name'] ?? (loc?.productDetails ?? 'Product Details'),
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (InvoiceTemplateConfig.showProductUnit) ...[
                    Text(
                      '${loc?.unit ?? 'Unit'}: ${p['unit']}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    '${loc?.salePrice ?? 'Sale Price'}: Rs ${p['sale_price']}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${loc?.buyPrice ?? 'Buy Price'}: Rs ${p['cost_price']}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${loc?.currentStock ?? 'Current Stock'}: ${p['stock']}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${loc?.reservedQty ?? 'Reserved Qty'}: ${p['reserved_qty']}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (customValues.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    Text(
                      loc?.customDetails ?? 'Custom Details:',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    ...customValues.map(
                      (e) => Text('${e['name']}: ${e['value']}'),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc?.close ?? 'Close'),
              ),
            ],
          );
        },
      );
    }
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
                    if (idx == 0)
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.dashboard,
                      );
                    if (idx == 2)
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.expenses,
                      );
                    if (idx == 3)
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.transaction,
                      );
                    if (idx == 4)
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.settings,
                      );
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
                      icon: Icon(Icons.account_balance_wallet),
                      label: 'Expenses',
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
                                  onAddStock: _showAddStockDialog,
                                  onEdit: _editProduct,
                                  onDelete: _deleteProduct,
                                  onInfo: _showSecretProductDetails,
                                  isMobile: width < 800,
                                  showCustomDetails: _showCustomDetails,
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
    final loc = AppLocalizations.of(context);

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
                  loc?.products ?? 'Products',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  loc?.productDesc ?? 'Master product list & stock overview',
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
            label: Text(loc?.addProduct ?? 'Add Product'),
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
    final loc = AppLocalizations.of(context);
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
                      label: loc?.searchProduct ?? 'Search product...',
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: AppDropdown<String>(
                      value: stockFilter,
                      label: loc?.stockFilter ?? 'Stock Filter',
                      items: [
                        DropdownMenuItem(
                          value: 'All',
                          child: Text(loc?.all ?? 'All'),
                        ),
                        DropdownMenuItem(
                          value: 'In Stock',
                          child: Text(loc?.inStock ?? 'In Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Low Stock',
                          child: Text(loc?.lowStock ?? 'Low Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Out of Stock',
                          child: Text(loc?.outOfStock ?? 'Out of Stock'),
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
                      label: loc?.searchProduct ?? 'Search product...',
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 200,
                    child: AppDropdown<String>(
                      value: stockFilter,
                      label: loc?.stockFilter ?? 'Stock Filter',
                      items: [
                        DropdownMenuItem(
                          value: 'All',
                          child: Text(loc?.all ?? 'All'),
                        ),
                        DropdownMenuItem(
                          value: 'In Stock',
                          child: Text(loc?.inStock ?? 'In Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Low Stock',
                          child: Text(loc?.lowStock ?? 'Low Stock'),
                        ),
                        DropdownMenuItem(
                          value: 'Out of Stock',
                          child: Text(loc?.outOfStock ?? 'Out of Stock'),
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
  final void Function(Map<String, dynamic>) onAddStock;
  final void Function(Map<String, dynamic>) onEdit;
  final void Function(Map<String, dynamic>) onDelete;
  final void Function(Map<String, dynamic>) onInfo;
  final bool isMobile;
  final bool showCustomDetails;

  const _ProductsListOrTable({
    required this.products,
    required this.onAddStock,
    required this.onEdit,
    required this.onDelete,
    required this.onInfo,
    required this.isMobile,
    required this.showCustomDetails,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    if (products.isEmpty) {
      return Center(
        child: Text(
          loc?.noProducts ?? 'No products found',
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
          final isManufactured = (p['is_manufactured'] as num?)?.toInt() == 1;

          final bool isSubUnitEnabled = p['is_sub_unit_enabled'] == 1;
          final String? subUnit = p['sub_unit']?.toString();
          final double convRate =
              (p['conversion_rate'] as num?)?.toDouble() ?? 1.0;
          final String baseUnit = p['unit']?.toString() ?? '';

          final formattedStockStr = StockFormatter.format(
            stock,
            baseUnit,
            isSubUnitEnabled: isSubUnitEnabled,
            subUnit: subUnit,
            conversionRate: convRate,
          );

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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                p['name'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              if (isManufactured)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Self-Mfg',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (showCustomDetails &&
                              p['custom_details'] != null &&
                              p['custom_details'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                p['custom_details'],
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        InvoiceTemplateConfig.showProductUnit
                            ? '${loc?.unit ?? 'Unit'}: ${p['unit']}  •  ${loc?.salePrice ?? 'Price'}: Rs ${price.toStringAsFixed(0)}'
                            : '${loc?.salePrice ?? 'Price'}: Rs ${price.toStringAsFixed(0)}',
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
                                ? (loc?.outOfStock ?? 'Out of Stock')
                                : (stock < 20
                                      ? (loc?.lowStock ?? 'Low Stock')
                                      : (loc?.inStock ?? 'In Stock')),
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${loc?.stockUpper ?? 'Stock'}: $formattedStockStr',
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isManufactured)
                      IconButton(
                        icon: const Icon(
                          Icons.add_box,
                          color: Colors.green,
                        ),
                        tooltip: 'Add Production / Stock',
                        onPressed: () => onAddStock(p),
                      ),
                    IconButton(
                      icon: const Icon(
                        Icons.info_outline,
                        color: Colors.blueGrey,
                      ),
                      onPressed: () => onInfo(p),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: AppColors.primary),
                      onPressed: () => onEdit(p),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => onDelete(p),
                    ),
                  ],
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
        columns: [
          DataColumn(label: Text(loc?.productUpper ?? 'PRODUCT')),
          if (InvoiceTemplateConfig.showProductUnit)
            DataColumn(label: Text(loc?.unitUpper ?? 'UNIT')),
          DataColumn(label: Text(loc?.unitPriceUpper ?? 'UNIT PRICE')),
          DataColumn(label: Text(loc?.stockUpper ?? 'STOCK')),
          DataColumn(label: Text(loc?.statusUpper ?? 'STATUS')),
          DataColumn(label: Text(loc?.actionUpper ?? 'ACTION')),
        ],
        items: products,
        buildRow: (p) {
          final stock = (p['stock'] as num).toDouble();
          final price = (p['sale_price'] as num).toDouble();
          final isManufactured = (p['is_manufactured'] as num?)?.toInt() == 1;

          final bool isSubUnitEnabled = p['is_sub_unit_enabled'] == 1;
          final String? subUnit = p['sub_unit']?.toString();
          final double convRate =
              (p['conversion_rate'] as num?)?.toDouble() ?? 1.0;
          final String baseUnit = p['unit']?.toString() ?? '';

          final formattedStockStr = StockFormatter.format(
            stock,
            baseUnit,
            isSubUnitEnabled: isSubUnitEnabled,
            subUnit: subUnit,
            conversionRate: convRate,
          );

          final Color statusColor = stock <= 0
              ? Theme.of(context).colorScheme.error
              : stock < 20
              ? AppColors.warning
              : AppColors.success;

          final String statusText = stock <= 0
              ? (loc?.outOfStock ?? 'Out of Stock')
              : stock < 20
              ? (loc?.lowStock ?? 'Low Stock')
              : (loc?.inStock ?? 'In Stock');

          return DataRow(
            cells: [
              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          p['name'],
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (isManufactured) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Self-Mfg',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (showCustomDetails &&
                        p['custom_details'] != null &&
                        p['custom_details'].toString().isNotEmpty)
                      Text(
                        p['custom_details'],
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (InvoiceTemplateConfig.showProductUnit)
                DataCell(Text(p['unit'])),
              DataCell(Text('Rs ${price.toStringAsFixed(0)}')),
              DataCell(Text(formattedStockStr)),
              DataCell(_StatusBadge(text: statusText, color: statusColor)),
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isManufactured)
                      IconButton(
                        icon: const Icon(
                          Icons.add_box,
                          size: 20,
                          color: Colors.green,
                        ),
                        tooltip: 'Add Production / Stock',
                        onPressed: () => onAddStock(p),
                      ),
                    IconButton(
                      icon: const Icon(
                        Icons.info_outline,
                        size: 20,
                        color: Colors.blueGrey,
                      ),
                      onPressed: () => onInfo(p),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 20),
                      onPressed: () => onEdit(p),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete,
                        size: 20,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => onDelete(p),
                    ),
                  ],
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
