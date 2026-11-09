import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
import 'package:inventory_management_system/data/daos/product_materials_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/product_custom_fields_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';

import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_secret_password_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/stock_adjustment_dao.dart';
import 'package:intl/intl.dart';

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
    await InvoiceTemplateConfig.initialize(businessId);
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
    final retailPriceCtrl = TextEditingController(
      text: (p['retail_price'] ?? 0).toString(),
    );
    final barcodeCtrl = TextEditingController(
      text: (p['barcode'] ?? '').toString(),
    );
    final minWholesaleQtyCtrl = TextEditingController(
      text: (p['wholesale_min_qty'] ?? 1.0).toString(),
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

    final existingMaterials = await ProductMaterialsDao.getMaterials(p['id']);
    final List<Map<String, dynamic>> materialsList = existingMaterials.map((m) {
      return {
        'material_product_id': m['material_product_id'] as int?,
        'ctrl': TextEditingController(
          text: (m['quantity_per_unit'] as num).toDouble().toString(),
        ),
      };
    }).toList();

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final loc = AppLocalizations.of(context);
          final availableMaterials = _allProducts
              .where((item) => item['id'] != p['id'])
              .toList();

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
                        labelText: '${loc?.salePrice ?? "Wholesale Price"} (Base Unit)',
                        prefixText: 'Rs ',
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
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: retailPriceCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Retail Price (MRP)',
                              prefixText: 'Rs ',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: minWholesaleQtyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Wholesale Min Qty',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: barcodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Barcode / SKU',
                        prefixIcon: Icon(Icons.qr_code_scanner),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('Self-Manufactured (In-House)'),
                      subtitle: const Text('Enable to define raw materials & in-house production'),
                      value: isManufactured,
                      onChanged: (v) =>
                          setStateDialog(() => isManufactured = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    if (isManufactured) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.precision_manufacturing, size: 18, color: Color(0xFF15803D)),
                                    SizedBox(width: 6),
                                    Text(
                                      'Raw Materials / Recipe (BOM)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ],
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    setStateDialog(() {
                                      materialsList.add({
                                        'material_product_id': null,
                                        'ctrl': TextEditingController(text: '1'),
                                      });
                                    });
                                  },
                                  icon: const Icon(Icons.add, size: 16, color: Color(0xFF15803D)),
                                  label: const Text('Add Material', style: TextStyle(fontSize: 12, color: Color(0xFF15803D))),
                                ),
                              ],
                            ),
                            if (materialsList.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'No raw materials configured. Click "+ Add Material" to select consumed products.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ...materialsList.asMap().entries.map((entry) {
                              final index = entry.key;
                              final m = entry.value;

                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: DropdownButtonFormField<int>(
                                        value: m['material_product_id'],
                                        decoration: const InputDecoration(
                                          labelText: 'Raw Material',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                        ),
                                        items: availableMaterials.map((prod) {
                                          return DropdownMenuItem<int>(
                                            value: prod['id'] as int,
                                            child: Text(
                                              '${prod['name']} (${prod['unit']})',
                                              style: const TextStyle(fontSize: 12.5),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (v) {
                                          setStateDialog(() {
                                            m['material_product_id'] = v;
                                          });
                                        },
                                        validator: (v) => v == null ? 'Select' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: m['ctrl'] as TextEditingController,
                                        decoration: InputDecoration(
                                          labelText: 'Qty / 1 ${unitCtrl.text.isNotEmpty ? unitCtrl.text : 'Unit'}',
                                          isDense: true,
                                          border: const OutlineInputBorder(),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                        ),
                                        keyboardType: TextInputType.number,
                                        style: const TextStyle(fontSize: 12.5),
                                        validator: (v) {
                                          final val = double.tryParse(v ?? '');
                                          if (val == null || val <= 0) return 'Invalid';
                                          return null;
                                        },
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () {
                                        setStateDialog(() {
                                          materialsList.removeAt(index);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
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
                    retailPrice: double.tryParse(retailPriceCtrl.text.trim()) ?? 0.0,
                    barcode: barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim(),
                    wholesaleMinQty: double.tryParse(minWholesaleQtyCtrl.text.trim()) ?? 1.0,
                    isSubUnitEnabled: isSubUnitEnabled,
                    subUnit: isSubUnitEnabled ? subUnitCtrl.text.trim() : null,
                    conversionRate: isSubUnitEnabled
                        ? (double.tryParse(convRateCtrl.text.trim()) ?? 1.0)
                        : 1.0,
                    isManufactured: isManufactured,
                  );

                  // Save materials / BOM recipe
                  if (isManufactured) {
                    await ProductMaterialsDao.saveMaterials(
                      businessId: businessId,
                      parentProductId: p['id'],
                      materials: materialsList.map((m) {
                        return {
                          'material_product_id': m['material_product_id'],
                          'quantity_per_unit': double.tryParse((m['ctrl'] as TextEditingController).text.trim()) ?? 1.0,
                        };
                      }).toList(),
                    );
                  } else {
                    await ProductMaterialsDao.saveMaterials(
                      businessId: businessId,
                      parentProductId: p['id'],
                      materials: [],
                    );
                  }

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
    final retailPriceCtrl = TextEditingController(text: '0');
    final barcodeCtrl = TextEditingController();
    final minWholesaleQtyCtrl = TextEditingController(text: '1');
    final List<Map<String, dynamic>> materialsList = [];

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
                        labelText: '${loc?.salePrice ?? "Wholesale Price"} (Base Unit)',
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
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: retailPriceCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Retail Price (MRP)',
                              prefixText: 'Rs ',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: minWholesaleQtyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Wholesale Min Qty',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: barcodeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Barcode / SKU',
                        prefixIcon: Icon(Icons.qr_code_scanner),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('Self-Manufactured (In-House)'),
                      subtitle: const Text('Enable to define raw materials & in-house production'),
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
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.precision_manufacturing, size: 18, color: Color(0xFF15803D)),
                                    SizedBox(width: 6),
                                    Text(
                                      'Raw Materials / Recipe (BOM)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ],
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    setStateDialog(() {
                                      materialsList.add({
                                        'material_product_id': null,
                                        'ctrl': TextEditingController(text: '1'),
                                      });
                                    });
                                  },
                                  icon: const Icon(Icons.add, size: 16, color: Color(0xFF15803D)),
                                  label: const Text('Add Material', style: TextStyle(fontSize: 12, color: Color(0xFF15803D))),
                                ),
                              ],
                            ),
                            if (materialsList.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'No raw materials configured. Click "+ Add Material" to select consumed products.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF4B5563)),
                                ),
                              ),
                            ...materialsList.asMap().entries.map((entry) {
                              final index = entry.key;
                              final m = entry.value;

                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: DropdownButtonFormField<int>(
                                        value: m['material_product_id'],
                                        decoration: const InputDecoration(
                                          labelText: 'Raw Material',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                        ),
                                        items: _allProducts.map((prod) {
                                          return DropdownMenuItem<int>(
                                            value: prod['id'] as int,
                                            child: Text(
                                              '${prod['name']} (${prod['unit']})',
                                              style: const TextStyle(fontSize: 12.5),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (v) {
                                          setStateDialog(() {
                                            m['material_product_id'] = v;
                                          });
                                        },
                                        validator: (v) => v == null ? 'Select' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: m['ctrl'] as TextEditingController,
                                        decoration: InputDecoration(
                                          labelText: 'Qty / 1 $unit',
                                          isDense: true,
                                          border: const OutlineInputBorder(),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                        ),
                                        keyboardType: TextInputType.number,
                                        style: const TextStyle(fontSize: 12.5),
                                        validator: (v) {
                                          final val = double.tryParse(v ?? '');
                                          if (val == null || val <= 0) return 'Invalid';
                                          return null;
                                        },
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () {
                                        setStateDialog(() {
                                          materialsList.removeAt(index);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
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
                    retailPrice: double.tryParse(retailPriceCtrl.text.trim()) ?? 0.0,
                    barcode: barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim(),
                    wholesaleMinQty: double.tryParse(minWholesaleQtyCtrl.text.trim()) ?? 1.0,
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

                  // Save raw materials / BOM recipe if self-manufactured
                  if (isManufactured && materialsList.isNotEmpty) {
                    await ProductMaterialsDao.saveMaterials(
                      businessId: businessId,
                      parentProductId: productId,
                      materials: materialsList.map((m) {
                        return {
                          'material_product_id': m['material_product_id'],
                          'quantity_per_unit': double.tryParse((m['ctrl'] as TextEditingController).text.trim()) ?? 1.0,
                        };
                      }).toList(),
                    );
                  }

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

  Future<void> _handleStockAdjustment(Map<String, dynamic> p) async {
    final ok = await AppSecretPasswordDialog.confirm(context);
    if (!ok) return;

    if (!mounted) return;
    await _showStockAdjustmentDialog(p);
  }

  Future<void> _showStockAdjustmentDialog(Map<String, dynamic> p) async {
    final businessId = await UserDao.getActiveBusinessId();
    final productId = p['id'] as int;
    final productName = p['name']?.toString() ?? 'Product';
    final unit = p['unit']?.toString() ?? 'PCS';

    double currentStock = (p['stock'] as num?)?.toDouble() ?? 0.0;
    List<Map<String, dynamic>> history = await StockAdjustmentDao.getHistory(productId);

    final zeroReasonCtrl = TextEditingController(text: 'Physical audit zero out');
    final targetQtyCtrl = TextEditingController();
    final customReasonCtrl = TextEditingController();
    int activeTab = 0; // 0: Adjust / Zero Out, 1: Audit History

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setStateDialog) {
          final isZero = currentStock <= 0.0001;

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 580,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: const Icon(Icons.tune_rounded, color: Color(0xFF0284C7), size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text(
                                  'Current Stock: ',
                                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isZero ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isZero ? const Color(0xFFFECACA) : const Color(0xFFA7F3D0),
                                    ),
                                  ),
                                  child: Text(
                                    '$currentStock $unit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: isZero ? const Color(0xFFDC2626) : const Color(0xFF059669),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(dialogCtx),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Safe Notice Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 18, color: Color(0xFF475569)),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Supplier purchase bills, customer invoices, and ledger calculations are NOT changed. All actions are logged for audit.',
                            style: TextStyle(fontSize: 11.5, color: Color(0xFF475569), height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Segmented Tabs
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setStateDialog(() => activeTab = 0),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: activeTab == 0 ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: activeTab == 0
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.04),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  'Adjust / Zero Out',
                                  style: TextStyle(
                                    fontWeight: activeTab == 0 ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 13,
                                    color: activeTab == 0 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setStateDialog(() => activeTab = 1),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: activeTab == 1 ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: activeTab == 1
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.04),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  'Audit History (${history.length})',
                                  style: TextStyle(
                                    fontWeight: activeTab == 1 ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 13,
                                    color: activeTab == 1 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  if (activeTab == 0) ...[
                    // QUICK ZERO OUT SECTION
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.exposure_zero, color: Color(0xFFDC2626), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Make Stock 0 (Zero Out)',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Sets available stock to 0 while preserving a batch snapshot so you can restore it anytime.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF7F1D1D)),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: zeroReasonCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Reason / Audit Note',
                              hintText: 'e.g. Physical count zero / Damaged goods / Recount',
                              isDense: true,
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isZero ? Colors.grey : const Color(0xFFDC2626),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: isZero
                                  ? null
                                  : () async {
                                      final confirm = await showDialog<bool>(
                                        context: dialogCtx,
                                        builder: (c) => AlertDialog(
                                          title: const Text('Confirm Stock Zero-Out'),
                                          content: Text(
                                            'Make stock 0 for $productName ($currentStock $unit)?\n\n'
                                            '• Supplier purchase bills & ledgers will NOT be changed.\n'
                                            '• A batch snapshot will be saved in audit history for restoration.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(c, false),
                                              child: const Text('Cancel'),
                                            ),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
                                              onPressed: () => Navigator.pop(c, true),
                                              child: const Text('Make Stock 0', style: TextStyle(color: Colors.white)),
                                            ),
                                          ],
                                        ),
                                      );

                                      if (confirm == true) {
                                        final success = await StockAdjustmentDao.zeroOutStock(
                                          businessId: businessId,
                                          productId: productId,
                                          reason: zeroReasonCtrl.text.trim(),
                                        );

                                        if (success) {
                                          final newHist = await StockAdjustmentDao.getHistory(productId);
                                          final updatedStock = await ProductDao.getCurrentStockBaseUnit(productId: productId);
                                          setStateDialog(() {
                                            currentStock = updatedStock;
                                            history = newHist;
                                          });
                                          await _loadProducts();

                                          if (mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Stock for $productName zeroed out! Audit log saved.'),
                                                backgroundColor: const Color(0xFF059669),
                                              ),
                                            );
                                          }
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.exposure_zero_rounded, size: 18),
                              label: Text(isZero ? 'Stock is Already 0' : 'Make Stock 0 (Zero Out Now)'),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // CUSTOM QUANTITY ADJUSTMENT SECTION
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.edit_note_rounded, color: Color(0xFF0284C7), size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Or Set Custom Quantity',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: targetQtyCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Qty ($unit)',
                                    isDense: true,
                                    border: const OutlineInputBorder(),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  ),
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: customReasonCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Reason',
                                    hintText: 'e.g. Recount',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  ),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0284C7),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                onPressed: () async {
                                  final val = double.tryParse(targetQtyCtrl.text.trim());
                                  if (val == null || val < 0) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Enter a valid stock quantity (>= 0)')),
                                    );
                                    return;
                                  }

                                  await StockAdjustmentDao.adjustStockCustom(
                                    businessId: businessId,
                                    productId: productId,
                                    targetStock: val,
                                    reason: customReasonCtrl.text.trim(),
                                  );

                                  final newHist = await StockAdjustmentDao.getHistory(productId);
                                  final updatedStock = await ProductDao.getCurrentStockBaseUnit(productId: productId);
                                  setStateDialog(() {
                                    currentStock = updatedStock;
                                    history = newHist;
                                    targetQtyCtrl.clear();
                                    customReasonCtrl.clear();
                                  });
                                  await _loadProducts();

                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Stock adjusted to $val $unit!'),
                                        backgroundColor: const Color(0xFF059669),
                                      ),
                                    );
                                  }
                                },
                                child: const Text('Update'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // AUDIT HISTORY LIST
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: history.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24.0),
                                child: Text(
                                  'No stock adjustments or zero-outs recorded for this product yet.',
                                  style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: history.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (c, idx) {
                                final h = history[idx];
                                final action = h['action_type']?.toString() ?? 'ADJUST';
                                final prevStock = (h['previous_stock'] as num?)?.toDouble() ?? 0.0;
                                final newStock = (h['new_stock'] as num?)?.toDouble() ?? 0.0;
                                final diff = (h['difference_qty'] as num?)?.toDouble() ?? 0.0;
                                final reason = h['reason']?.toString() ?? '';
                                final dateStr = h['created_at']?.toString() ?? '';
                                final snapshotStr = h['batches_snapshot']?.toString();
                                final hasSnapshot = snapshotStr != null && snapshotStr.trim().isNotEmpty && snapshotStr != '[]';

                                String formattedDate = dateStr;
                                try {
                                  final dt = DateTime.parse(dateStr);
                                  formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(dt);
                                } catch (_) {}

                                Color badgeColor = const Color(0xFF0284C7);
                                Color badgeBg = const Color(0xFFF0F9FF);
                                String badgeLabel = 'ADJUST';

                                if (action == 'ZERO_OUT') {
                                  badgeColor = const Color(0xFFDC2626);
                                  badgeBg = const Color(0xFFFEF2F2);
                                  badgeLabel = 'ZERO OUT';
                                } else if (action == 'RESTORE') {
                                  badgeColor = const Color(0xFF059669);
                                  badgeBg = const Color(0xFFECFDF5);
                                  badgeLabel = 'RESTORED';
                                }

                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: badgeBg,
                                              borderRadius: BorderRadius.circular(5),
                                              border: Border.all(color: badgeColor.withOpacity(0.3)),
                                            ),
                                            child: Text(
                                              badgeLabel,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: badgeColor,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            formattedDate,
                                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            '$prevStock $unit  ➔  $newStock $unit',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: diff >= 0 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '${diff >= 0 ? '+' : ''}$diff $unit',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: diff >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (reason.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'Reason: $reason',
                                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                                        ),
                                      ],
                                      if (action == 'ZERO_OUT' && hasSnapshot && isZero) ...[
                                        const SizedBox(height: 6),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton.icon(
                                            style: TextButton.styleFrom(
                                              foregroundColor: const Color(0xFF059669),
                                              backgroundColor: const Color(0xFFECFDF5),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                            ),
                                            icon: const Icon(Icons.restore_rounded, size: 15),
                                            label: const Text(
                                              'Restore Stock',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                                            ),
                                            onPressed: () async {
                                              final confirmRestore = await showDialog<bool>(
                                                context: dialogCtx,
                                                builder: (c) => AlertDialog(
                                                  title: const Text('Restore Stock'),
                                                  content: Text(
                                                    'Restore the previous batches for $productName ($prevStock $unit)?',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.pop(c, false),
                                                      child: const Text('Cancel'),
                                                    ),
                                                    ElevatedButton(
                                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                                                      onPressed: () => Navigator.pop(c, true),
                                                      child: const Text('Restore Stock', style: TextStyle(color: Colors.white)),
                                                    ),
                                                  ],
                                                ),
                                              );

                                              if (confirmRestore == true) {
                                                await StockAdjustmentDao.restoreStock(
                                                  adjustmentId: h['id'] as int,
                                                  businessId: businessId,
                                                );

                                                final newHist = await StockAdjustmentDao.getHistory(productId);
                                                final updatedStock = await ProductDao.getCurrentStockBaseUnit(productId: productId);
                                                setStateDialog(() {
                                                  currentStock = updatedStock;
                                                  history = newHist;
                                                });
                                                await _loadProducts();

                                                if (mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      content: Text('Stock restored back to $updatedStock $unit!'),
                                                      backgroundColor: const Color(0xFF059669),
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showSecretProductDetails(Map<String, dynamic> p) async {
    final ok = await AppSecretPasswordDialog.confirm(context);
    if (!ok) return;

    if (!mounted) return;
    final customValues = await ProductCustomFieldsDao.getProductValues(
      p['id'],
    );
    final consumptionSummary = await ProductMaterialsDao.getConsumptionSummaryForProduct(
      p['id'],
    );
    final usageSummary = await ProductMaterialsDao.getUsageSummaryForMaterial(
      p['id'],
    );

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) {
          final loc = AppLocalizations.of(context);
          final isManufactured = (p['is_manufactured'] as num?)?.toInt() == 1;
          final isSubUnit = p['is_sub_unit_enabled'] == 1;
          final subUnit = p['sub_unit']?.toString();
          final conv = (p['conversion_rate'] as num?)?.toDouble() ?? 1.0;
          final base = p['unit']?.toString() ?? 'PCS';

          final sold = (p['total_sold'] as num?)?.toDouble() ?? 0.0;
          final consumedInMfr = (p['consumed_in_mfr'] as num?)?.toDouble() ?? 0.0;

          final soldStr = StockFormatter.format(
            sold,
            base,
            isSubUnitEnabled: isSubUnit,
            subUnit: subUnit,
            conversionRate: conv,
          );

          final consumedStr = StockFormatter.format(
            consumedInMfr,
            base,
            isSubUnitEnabled: isSubUnit,
            subUnit: subUnit,
            conversionRate: conv,
          );

          final totalOutflowStr = StockFormatter.format(
            sold + consumedInMfr,
            base,
            isSubUnitEnabled: isSubUnit,
            subUnit: subUnit,
            conversionRate: conv,
          );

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
                    'Wholesale: Rs ${p['sale_price']}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  if ((p['retail_price'] as num?) != null && (p['retail_price'] as num) > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Retail: Rs ${p['retail_price']}',
                      style: const TextStyle(fontSize: 15, color: Color(0xFF0D9488), fontWeight: FontWeight.w600),
                    ),
                  ],
                  if (p['barcode'] != null && p['barcode'].toString().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.qr_code_scanner, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(
                          'Barcode: ${p['barcode']}',
                          style: const TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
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
                    '${loc?.currentStock ?? 'Current Stock'}: ${p['stock']} $base',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (isManufactured) ...[
                    Text(
                      'Total Mfg Sold: $soldStr',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ] else ...[
                    if (sold > 0)
                      Text(
                        'Total Direct Sold: $soldStr',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    if (consumedInMfr > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Total Used in Mfg: $consumedStr',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ],
                    if (sold > 0 && consumedInMfr > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Total Outflow (Sold + Mfg): $totalOutflowStr',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 8),
                  Text(
                    '${loc?.reservedQty ?? 'Reserved Qty'}: ${p['reserved_qty']}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (consumptionSummary.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    const Row(
                      children: [
                        Icon(Icons.science_outlined, size: 18, color: Color(0xFF15803D)),
                        SizedBox(width: 6),
                        Text(
                          'Raw Materials Required & Consumed:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...consumptionSummary.map((m) {
                      final matName = m['material_name'] ?? 'Material';
                      final matUnit = m['material_unit'] ?? 'Unit';
                      final qtyPerUnit = m['quantity_per_unit'];
                      final totalConsumed = m['total_consumed'] ?? 0;
                      final curStock = m['current_stock'] ?? 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$matName ($matUnit)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '• Recipe: $qtyPerUnit $matUnit per 1 $base',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                            ),
                            Text(
                              '• Total Raw Material Consumed: $totalConsumed $matUnit',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                            Text(
                              '• Available Material Stock: $curStock $matUnit',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  if (usageSummary.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    const Row(
                      children: [
                        Icon(Icons.precision_manufacturing_outlined, size: 18, color: Color(0xFFD97706)),
                        SizedBox(width: 6),
                        Text(
                          'Used as Material in Self-Manufacturing:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...usageSummary.map((u) {
                      final parentName = u['parent_product_name'] ?? 'Finished Product';
                      final parentUnit = u['parent_product_unit'] ?? 'PCS';
                      final qtyPerUnit = u['quantity_per_unit'];
                      final parentSold = u['parent_total_sold'] ?? 0;
                      final consumedQty = u['consumed_qty'] ?? 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$parentName (Sold: $parentSold $parentUnit)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF92400E)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '• Consumes $qtyPerUnit $base per 1 $parentUnit',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                            ),
                            Text(
                              '• Total Used by this Product: $consumedQty $base',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      },
      child: LayoutBuilder(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ProductSummaryCards(
                            products: _allProducts,
                            activeFilter: _stockFilter,
                            onFilterSelected: (filter) {
                              setState(() {
                                _stockFilter = filter;
                                _applyFilters();
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          _FilterBar(
                            searchController: _searchCtrl,
                            stockFilter: _stockFilter,
                            onFilterChanged: (v) {
                              _stockFilter = v;
                              _applyFilters();
                            },
                          ),
                        ],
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
                                  onStockAdjustment: _handleStockAdjustment,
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
    ),
    );
  }
}

/* ========================== SUMMARY CARDS ========================== */

class _ProductSummaryCards extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  final String activeFilter;
  final ValueChanged<String> onFilterSelected;

  const _ProductSummaryCards({
    required this.products,
    required this.activeFilter,
    required this.onFilterSelected,
  });

  @override
  Widget build(BuildContext context) {
    final total = products.length;
    final inStock = products.where((p) => (p['stock'] as num).toDouble() >= 20).length;
    final lowStock = products.where((p) {
      final s = (p['stock'] as num).toDouble();
      return s > 0 && s < 20;
    }).length;
    final outOfStock = products.where((p) => (p['stock'] as num).toDouble() <= 0).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 750;

        final cards = [
          _StatCard(
            title: 'TOTAL PRODUCTS',
            value: '$total',
            icon: Icons.inventory_2_rounded,
            color: const Color(0xFF4F46E5),
            isSelected: activeFilter == 'All',
            onTap: () => onFilterSelected('All'),
          ),
          _StatCard(
            title: 'IN STOCK',
            value: '$inStock',
            icon: Icons.check_circle_rounded,
            color: const Color(0xFF10B981),
            isSelected: activeFilter == 'In Stock',
            onTap: () => onFilterSelected('In Stock'),
          ),
          _StatCard(
            title: 'LOW STOCK',
            value: '$lowStock',
            icon: Icons.warning_amber_rounded,
            color: const Color(0xFFF59E0B),
            isSelected: activeFilter == 'Low Stock',
            onTap: () => onFilterSelected('Low Stock'),
          ),
          _StatCard(
            title: 'OUT OF STOCK',
            value: '$outOfStock',
            icon: Icons.remove_circle_outline_rounded,
            color: const Color(0xFFEF4444),
            isSelected: activeFilter == 'Out of Stock',
            onTap: () => onFilterSelected('Out of Stock'),
          ),
        ];

        if (isNarrow) {
          return SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(width: 190, child: cards[i]),
            ),
          );
        }

        return Row(
          children: cards
              .map((c) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: c,
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.06) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected ? color.withOpacity(0.1) : Colors.black.withOpacity(0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: isSelected ? color : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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

/* ========================== PRODUCTS LIST OR TABLE ========================== */

class _ProductsListOrTable extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  final void Function(Map<String, dynamic>) onAddStock;
  final void Function(Map<String, dynamic>) onStockAdjustment;
  final void Function(Map<String, dynamic>) onEdit;
  final void Function(Map<String, dynamic>) onDelete;
  final void Function(Map<String, dynamic>) onInfo;
  final bool isMobile;
  final bool showCustomDetails;

  const _ProductsListOrTable({
    required this.products,
    required this.onAddStock,
    required this.onStockAdjustment,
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
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inventory_2_outlined, size: 54, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                loc?.noProducts ?? 'No products found',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 4),
              Text(
                'Try adjusting your search or filters',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
            ],
          ),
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
          final totalSold = (p['total_sold'] as num?)?.toDouble() ?? 0.0;
          final String? materialsConsumedText = p['materials_consumed_text']?.toString();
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

          final formattedSoldStr = StockFormatter.format(
            totalSold,
            baseUnit,
            isSubUnitEnabled: isSubUnitEnabled,
            subUnit: subUnit,
            conversionRate: convRate,
          );

          final Color statusColor = stock <= 0
              ? const Color(0xFFEF4444)
              : stock < 20
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF10B981);

          final String statusText = stock <= 0
              ? (loc?.outOfStock ?? 'Out of Stock')
              : stock < 20
                  ? (loc?.lowStock ?? 'Low Stock')
                  : (loc?.inStock ?? 'In Stock');

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isManufactured
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isManufactured
                              ? const Color(0xFFA7F3D0)
                              : const Color(0xFFC7D2FE),
                        ),
                      ),
                      child: Icon(
                        isManufactured
                            ? Icons.precision_manufacturing_outlined
                            : Icons.inventory_2_outlined,
                        size: 22,
                        color: isManufactured
                            ? const Color(0xFF059669)
                            : const Color(0xFF4F46E5),
                      ),
                    ),
                    Positioned(
                      top: -4,
                      left: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '#${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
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
                              fontSize: 15,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (isManufactured)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFF86EFAC)),
                              ),
                              child: const Text(
                                'Self-Mfg',
                                style: TextStyle(
                                  color: Color(0xFF15803D),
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
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'Price: Rs ${CurrencyFormatter.format(price)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p['unit']?.toString().toUpperCase() ?? 'PCS',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _StatusBadge(text: statusText, color: statusColor),
                          Text(
                            'Stock: $formattedStockStr',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                          ),
                          if (totalSold > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Text(
                                'Sold: $formattedSoldStr',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                          if (isManufactured && totalSold > 0 && materialsConsumedText != null && materialsConsumedText.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFFDE68A)),
                              ),
                              child: Text(
                                'Used: $materialsConsumedText',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isManufactured)
                          _ActionIconButton(
                            icon: Icons.add_box_rounded,
                            color: const Color(0xFF059669),
                            backgroundColor: const Color(0xFFECFDF5),
                            tooltip: 'Add Production',
                            onPressed: () => onAddStock(p),
                          ),
                        if (InvoiceTemplateConfig.enableStockAdjustment) ...[
                          const SizedBox(width: 4),
                          _ActionIconButton(
                            icon: Icons.tune_rounded,
                            color: const Color(0xFF0284C7),
                            backgroundColor: const Color(0xFFF0F9FF),
                            tooltip: 'Zero Out / Adjust Stock',
                            onPressed: () => onStockAdjustment(p),
                          ),
                        ],
                        const SizedBox(width: 4),
                        _ActionIconButton(
                          icon: Icons.info_outline_rounded,
                          color: const Color(0xFF4F46E5),
                          backgroundColor: const Color(0xFFEEF2FF),
                          tooltip: 'View Details',
                          onPressed: () => onInfo(p),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ActionIconButton(
                          icon: Icons.edit_outlined,
                          color: const Color(0xFFD97706),
                          backgroundColor: const Color(0xFFFFFBEB),
                          tooltip: 'Edit',
                          onPressed: () => onEdit(p),
                        ),
                        const SizedBox(width: 4),
                        _ActionIconButton(
                          icon: Icons.delete_outline_rounded,
                          color: const Color(0xFFDC2626),
                          backgroundColor: const Color(0xFFFEF2F2),
                          tooltip: 'Delete',
                          onPressed: () => onDelete(p),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AppPaginatedTable<Map<String, dynamic>>(
        columns: [
          const DataColumn(
            label: Text(
              '#',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.productUpper ?? 'PRODUCT',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          if (InvoiceTemplateConfig.showProductUnit)
            DataColumn(
              label: Text(
                loc?.unitUpper ?? 'UNIT',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
              ),
            ),
          DataColumn(
            label: Text(
              loc?.unitPriceUpper ?? 'UNIT PRICE',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.stockUpper ?? 'STOCK',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.statusUpper ?? 'STATUS',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
          DataColumn(
            label: Text(
              loc?.actionUpper ?? 'ACTION',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF475569)),
            ),
          ),
        ],
        items: products,
        buildIndexedRow: (index, p) {
          final stock = (p['stock'] as num).toDouble();
          final totalSold = (p['total_sold'] as num?)?.toDouble() ?? 0.0;
          final String? materialsConsumedText = p['materials_consumed_text']?.toString();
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

          final formattedSoldStr = StockFormatter.format(
            totalSold,
            baseUnit,
            isSubUnitEnabled: isSubUnitEnabled,
            subUnit: subUnit,
            conversionRate: convRate,
          );

          final Color statusColor = stock <= 0
              ? const Color(0xFFEF4444)
              : stock < 20
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF10B981);

          final String statusText = stock <= 0
              ? (loc?.outOfStock ?? 'Out of Stock')
              : stock < 20
                  ? (loc?.lowStock ?? 'Low Stock')
                  : (loc?.inStock ?? 'In Stock');

          return DataRow(
            cells: [
              // SR NO
              DataCell(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ),

              // Product Name & Badge
              DataCell(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isManufactured
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isManufactured
                                ? const Color(0xFFA7F3D0)
                                : const Color(0xFFC7D2FE),
                          ),
                        ),
                        child: Icon(
                          isManufactured
                              ? Icons.precision_manufacturing_outlined
                              : Icons.inventory_2_outlined,
                          size: 18,
                          color: isManufactured
                              ? const Color(0xFF059669)
                              : const Color(0xFF4F46E5),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                p['name'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              if (isManufactured) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFF86EFAC)),
                                  ),
                                  child: const Text(
                                    'Self-Mfg',
                                    style: TextStyle(
                                      color: Color(0xFF15803D),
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
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Unit
              if (InvoiceTemplateConfig.showProductUnit)
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      p['unit']?.toString().toUpperCase() ?? 'PCS',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ),

              // Unit Price
              DataCell(
                Text(
                  'Rs ${CurrencyFormatter.format(price)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),

              // Stock & Sold / Consumed
              DataCell(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formattedStockStr,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: stock <= 0 ? const Color(0xFFDC2626) : const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    if (totalSold > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, left: 16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFDBEAFE)),
                          ),
                          child: Text(
                            'Sold: $formattedSoldStr',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                      ),
                    if (isManufactured && totalSold > 0 && materialsConsumedText != null && materialsConsumedText.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, left: 16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Text(
                            'Used: $materialsConsumedText',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Status
              DataCell(_StatusBadge(text: statusText, color: statusColor)),

              // Actions
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isManufactured) ...[
                      _ActionIconButton(
                        icon: Icons.add_box_rounded,
                        color: const Color(0xFF059669),
                        backgroundColor: const Color(0xFFECFDF5),
                        tooltip: 'Add Production / Stock',
                        onPressed: () => onAddStock(p),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (InvoiceTemplateConfig.enableStockAdjustment) ...[
                      _ActionIconButton(
                        icon: Icons.tune_rounded,
                        color: const Color(0xFF0284C7),
                        backgroundColor: const Color(0xFFF0F9FF),
                        tooltip: 'Zero Out Stock / Adjust & Audit History',
                        onPressed: () => onStockAdjustment(p),
                      ),
                      const SizedBox(width: 6),
                    ],
                    _ActionIconButton(
                      icon: Icons.info_outline_rounded,
                      color: const Color(0xFF4F46E5),
                      backgroundColor: const Color(0xFFEEF2FF),
                      tooltip: 'View Details & Secret Cost',
                      onPressed: () => onInfo(p),
                    ),
                    const SizedBox(width: 6),
                    _ActionIconButton(
                      icon: Icons.edit_outlined,
                      color: const Color(0xFFD97706),
                      backgroundColor: const Color(0xFFFFFBEB),
                      tooltip: 'Edit Product',
                      onPressed: () => onEdit(p),
                    ),
                    const SizedBox(width: 6),
                    _ActionIconButton(
                      icon: Icons.delete_outline_rounded,
                      color: const Color(0xFFDC2626),
                      backgroundColor: const Color(0xFFFEF2F2),
                      tooltip: 'Delete Product',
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

/* ========================== ACTION BUTTON ========================== */

class _ActionIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String tooltip;
  final VoidCallback onPressed;

  const _ActionIconButton({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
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
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
