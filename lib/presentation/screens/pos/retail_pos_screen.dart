import 'dart:convert';
import 'package:inventory_management_system/data/daos/sale_custom_fields_dao.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:intl/intl.dart';

import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';

import 'package:inventory_management_system/core/domain/enums/payment_type.dart';

import 'package:inventory_management_system/core/utils/currency_formatter.dart';

import 'package:inventory_management_system/core/utils/stock_formatter.dart';

import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/walkin_customer_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/add_party_dialog.dart';

import 'package:inventory_management_system/data/daos/product_dao.dart';

import 'package:inventory_management_system/data/daos/transaction_dao.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';

import 'package:inventory_management_system/data/database/database_helper.dart';

import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';

import 'package:inventory_management_system/services/cloud_sync_service.dart';

import 'package:inventory_management_system/services/pdf_service.dart';

import 'package:inventory_management_system/services/transaction_service.dart';

import '../../../l10n/app_localizations.dart';

enum _CheckoutPrintMode { none, thermal, normal }

class RetailPosScreen extends StatefulWidget {

  const RetailPosScreen({super.key});

  @override

  State<RetailPosScreen> createState() => _RetailPosScreenState();

}

class _PosCartItem {
  final Map<String, dynamic> product;
  double quantity;
  double price;
  bool sellInSubUnit;
  String? serialNo;
  String? modelNote;
  Map<String, String> customFieldValues;
  final TextEditingController qtyController;
  final FocusNode qtyFocusNode;

  _PosCartItem({
    required this.product,
    this.quantity = 1.0,
    required this.price,
    this.sellInSubUnit = false,
    this.serialNo,
    this.modelNote,
    Map<String, String>? customFieldValues,
  })  : customFieldValues = customFieldValues ?? {},
        qtyController = TextEditingController(text: formatQty(quantity)),
        qtyFocusNode = FocusNode();

  static String formatQty(double q) {

    if (q == q.roundToDouble()) {

      return q.toInt().toString();

    }

    String s = q.toStringAsFixed(3);

    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {

      s = s.substring(0, s.length - 1);

    }

    return s;

  }

  void dispose() {

    qtyController.dispose();

    qtyFocusNode.dispose();

  }

  String get baseUnit => product['unit']?.toString() ?? 'PCS';

  String? get subUnit => product['sub_unit']?.toString();

  bool get isSubUnitEnabled => product['is_sub_unit_enabled'] == 1 && subUnit != null && subUnit!.isNotEmpty;

  double get conversionRate => (product['conversion_rate'] as num?)?.toDouble() ?? 1.0;

  String get activeUnit => (isSubUnitEnabled && sellInSubUnit) ? subUnit! : baseUnit;

  double get baseQuantity => (isSubUnitEnabled && sellInSubUnit)

      ? (quantity / (conversionRate > 0 ? conversionRate : 1.0))

      : quantity;

  double get total => quantity * price;

}

class _RetailPosScreenState extends State<RetailPosScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);

  int currentBusinessId = 1;

  Map<String, dynamic>? activeUser;

  Map<String, dynamic>? walkInCustomer;
  Map<String, dynamic>? selectedCustomer;
  Map<String, String>? walkInDetails;
  bool enableImeiSerial = false;
  bool isReservedSale = false;
  List<Map<String, dynamic>> saleCustomFields = [];
  bool askCustomerFatherName = false;
  bool askCustomerCnic = false;

  List<Map<String, dynamic>> allProducts = [];

  List<Map<String, dynamic>> filteredProducts = [];

  final List<_PosCartItem> cart = [];

  final TextEditingController barcodeSearchCtrl = TextEditingController();

  final FocusNode barcodeFocusNode = FocusNode();

  final TextEditingController billNoCtrl = TextEditingController();

  final TextEditingController discountCtrl = TextEditingController(text: '0');

  final TextEditingController cashReceivedCtrl = TextEditingController();

  bool isDiscountPercent = false;

  PaymentType selectedPaymentType = PaymentType.cash;

  bool isSaving = false;
  _CheckoutPrintMode? _activePrintMode;

  bool isLoading = true;

  double todaysRetailSales = 0.0;

  int todaysBillCount = 0;

  @override

  void initState() {

    super.initState();

    _loadInitialData();

    CloudSyncService().syncFinishedTrigger.addListener(_loadInitialData);

  }

  @override

  void dispose() {

    CloudSyncService().syncFinishedTrigger.removeListener(_loadInitialData);

    for (final item in cart) {

      item.dispose();

    }

    barcodeSearchCtrl.dispose();

    barcodeFocusNode.dispose();

    billNoCtrl.dispose();

    discountCtrl.dispose();

    cashReceivedCtrl.dispose();

    super.dispose();

  }

  Future<void> _loadInitialData() async {

    setState(() => isLoading = true);

    try {

      currentBusinessId = await UserDao.getActiveBusinessId();

      activeUser = await UserDao.getActiveUserRow();

      // Ensure Walk-in customer exists

      walkInCustomer = await PartyDao.getOrCreateWalkInCustomer(currentBusinessId);
      final settings = await BusinessSettingsDao.getSettings(currentBusinessId);
      if (settings != null) {
        enableImeiSerial = (settings['enable_imei_serial'] ?? 0) == 1;
        askCustomerFatherName = (settings['ask_customer_father_name'] ?? 0) == 1;
        askCustomerCnic = (settings['ask_customer_cnic'] ?? 0) == 1;
      }
      saleCustomFields = await SaleCustomFieldsDao.getFields(currentBusinessId);

      // Load products with stock

      allProducts = await ProductDao.getAll(businessId: currentBusinessId);

      filteredProducts = List.from(allProducts);

      // Next bill number

      billNoCtrl.text = await TransactionDao.getNextSaleBillNo(currentBusinessId);

      // Load today's counter stats

      await _loadDailyCounterStats();

    } catch (e) {

      debugPrint('Error loading POS data: $e');

    } finally {

      if (mounted) setState(() => isLoading = false);

      _refocusBarcode();

    }

  }

  Future<void> _loadDailyCounterStats() async {

    try {

      final db = await DatabaseHelper.instance.database;

      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final res = await db.rawQuery('''

        SELECT 

          COUNT(*) as bill_count,

          ROUND(IFNULL(SUM(total), 0), 2) as total_sales

        FROM transactions

        WHERE business_id = ? 

          AND type = 'sale' 

          AND is_deleted = 0 

          AND sale_channel = 'RETAIL'

          AND date(COALESCE(transaction_date, created_at)) = date(?)

      ''', [currentBusinessId, todayStr]);

      if (res.isNotEmpty) {

        todaysBillCount = (res.first['bill_count'] as num?)?.toInt() ?? 0;

        todaysRetailSales = (res.first['total_sales'] as num?)?.toDouble() ?? 0.0;

      }

    } catch (_) {}

  }

  void _refocusBarcode() {

    WidgetsBinding.instance.addPostFrameCallback((_) {

      if (mounted && barcodeFocusNode.canRequestFocus) {

        barcodeFocusNode.requestFocus();

      }

    });

  }

  void _onSearchChanged(String query) {

    final q = query.trim().toLowerCase();

    setState(() {

      if (q.isEmpty) {

        filteredProducts = List.from(allProducts);

      } else {

        filteredProducts = allProducts.where((p) {

          final name = (p['name'] ?? '').toString().toLowerCase();

          final barcode = (p['barcode'] ?? '').toString().toLowerCase();

          final unit = (p['unit'] ?? '').toString().toLowerCase();

          return name.contains(q) || barcode.contains(q) || unit.contains(q);

        }).toList();

      }

    });

  }

  void _handleBarcodeSubmitted(String val) {

    final raw = val.trim();

    if (raw.isEmpty) return;

    // Check if user entered quantity prefix/suffix with *, e.g. "3.5*BARCODE" or "BARCODE*3.5"
    double customQty = 1.0;

    String scanned = raw;

    if (raw.contains('*')) {

      final parts = raw.split('*');

      if (parts.length == 2) {

        final p1 = double.tryParse(parts[0].trim());

        final p2 = double.tryParse(parts[1].trim());

        if (p1 != null && p1 > 0) {

          customQty = p1;

          scanned = parts[1].trim();

        } else if (p2 != null && p2 > 0) {

          customQty = p2;

          scanned = parts[0].trim();

        }

      }

    }

    // Check exact barcode match first

    final match = allProducts.firstWhere(

      (p) => (p['barcode']?.toString().trim().toLowerCase() ?? '') == scanned.toLowerCase(),

      orElse: () => allProducts.firstWhere(

        (p) => (p['name']?.toString().trim().toLowerCase() ?? '') == scanned.toLowerCase(),

        orElse: () => <String, dynamic>{},

      ),

    );

    if (match.isNotEmpty) {

      _addToCart(match, quantity: customQty);

      SystemSound.play(SystemSoundType.click);

      barcodeSearchCtrl.clear();

      _onSearchChanged('');

    } else {

      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(

          content: Text('${loc?.noProductFoundForBarcode ?? 'No product found for barcode:'} "$scanned"'),

          duration: const Duration(seconds: 2),

          backgroundColor: Colors.red.shade700,

        ),

      );

    }

    _refocusBarcode();

  }

  double _resolveProductRetailPrice(Map<String, dynamic> product, {bool isSubUnit = false}) {

    final rawRetail = (product['retail_price'] as num?)?.toDouble() ?? 0.0;

    final rawWholesale = (product['sale_price'] as num?)?.toDouble() ?? 0.0;

    final conv = (product['conversion_rate'] as num?)?.toDouble() ?? 1.0;

    // If retail price is set and > 0, use it; else fallback to wholesale price

    final double basePrice = rawRetail > 0 ? rawRetail : rawWholesale;

    if (isSubUnit && conv > 0) {

      return double.parse((basePrice / conv).toStringAsFixed(2));

    }

    return basePrice;

  }

  _PosCartItem _createCartItem({
    required Map<String, dynamic> product,
    double quantity = 1.0,
    required double price,
    bool sellInSubUnit = false,
    String? serialNo,
    String? modelNote,
    Map<String, String>? customFieldValues,
  }) {
    final item = _PosCartItem(
      product: product,
      quantity: quantity,
      price: price,
      sellInSubUnit: sellInSubUnit,
      serialNo: serialNo,
      modelNote: modelNote,
      customFieldValues: customFieldValues,
    );

    item.qtyFocusNode.addListener(() {

      if (!item.qtyFocusNode.hasFocus) {

        final parsed = double.tryParse(item.qtyController.text.trim());

        if (parsed == null || parsed <= 0) {

          item.qtyController.text = _PosCartItem.formatQty(item.quantity);

        } else {

          final rounded = double.parse(parsed.toStringAsFixed(3));

          item.quantity = rounded;

          item.qtyController.text = _PosCartItem.formatQty(rounded);

          if (mounted) setState(() {});

        }

      }

    });

    return item;

  }

  void _addToCart(Map<String, dynamic> product, {double quantity = 1.0}) {

    final int productId = product['id'] as int;

    final existingIndex = cart.indexWhere((item) => item.product['id'] == productId);

    if (existingIndex >= 0) {

      final newQty = cart[existingIndex].quantity + quantity;

      _updateItemQuantity(existingIndex, newQty);

    } else {

      final initialPrice = _resolveProductRetailPrice(product, isSubUnit: false);

      setState(() {

        cart.add(_createCartItem(

          product: product,

          quantity: quantity,

          price: initialPrice,

          sellInSubUnit: false,

        ));

      });

    }

  }

  void _updateItemQuantity(int index, double newQty) {

    if (index < 0 || index >= cart.length) return;

    if (newQty <= 0) {

      _removeFromCart(index);

    } else {

      setState(() {

        final rounded = double.parse(newQty.toStringAsFixed(3));

        cart[index].quantity = rounded;

        cart[index].qtyController.text = _PosCartItem.formatQty(rounded);

      });

    }

  }

  void _removeFromCart(int index) {

    if (index < 0 || index >= cart.length) return;

    setState(() {

      final removed = cart.removeAt(index);

      removed.dispose();

    });

    _refocusBarcode();

  }

  void _toggleSubUnit(int index, bool sellInSubUnit) {

    final item = cart[index];

    if (item.sellInSubUnit == sellInSubUnit) return;

    setState(() {

      item.sellInSubUnit = sellInSubUnit;

      item.price = _resolveProductRetailPrice(item.product, isSubUnit: sellInSubUnit);

    });

  }

  
  Future<void> _showImeiDialog(int index) async {
    if (index < 0 || index >= cart.length || saleCustomFields.isEmpty) return;
    final item = cart[index];

    final Map<String, TextEditingController> fieldControllers = {
      for (final f in saleCustomFields)
        f['name'] as String: TextEditingController(
          text: item.customFieldValues[f['name']] ?? '',
        ),
    };

    void saveCustomValues(BuildContext ctx) {
      final Map<String, String> values = {};
      for (final f in saleCustomFields) {
        final name = f['name'] as String;
        final val = fieldControllers[name]?.text.trim() ?? '';
        if (val.isNotEmpty) {
          values[name] = val;
        }
      }
      setState(() {
        item.customFieldValues = values;
        item.serialNo = values.isNotEmpty
            ? values.entries.map((e) => "${e.key}: ${e.value}").join(' | ')
            : null;
      });
      Navigator.pop(ctx);
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.dashboard_customize_outlined, color: Color(0xFF0D9488)),
            const SizedBox(width: 8),
            Text(loc?.productSaleAttributes ?? 'Product Sale Attributes', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.product['name'] ?? '',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 6),
              Text(
                loc?.productSaleAttributesDesc ?? 'These attributes are recorded on this sale invoice only without altering catalog inventory.',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 14),
              ...saleCustomFields.map((f) {
                final name = f['name'] as String;
                final isReq = f['is_required'] == 1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: fieldControllers[name],
                    decoration: InputDecoration(
                      labelText: '$name${isReq ? " *" : ""}',
                      hintText: 'Enter $name',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                item.customFieldValues.clear();
                item.serialNo = null;
              });
              Navigator.pop(ctx);
            },
            child: Text(loc?.clearBtn ?? 'Clear', style: const TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            onPressed: () => saveCustomValues(ctx),
            child: Text(loc?.saveDetails ?? 'Save Details'),
          ),
        ],
      ),
    );
    for (final c in fieldControllers.values) {
      c.dispose();
    }
  }

  Future<void> _showCustomerSelectOrAddDialog() async {
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> customers = await PartyDao.getByType(
      businessId: currentBusinessId,
      type: 'customer',
    );
    List<Map<String, dynamic>> filteredList = List.from(customers);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(loc?.customerAllocation ?? 'Customer Allocation', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(loc?.newClient ?? 'New Client', style: const TextStyle(fontSize: 12)),
                  onPressed: () async {
                    await showDialog(
                      context: context,
                      builder: (_) => AddPartyDialog(
                        businessId: currentBusinessId,
                        type: 'customer',
                        onPartyAdded: (newParty) {
                          setState(() {
                            selectedCustomer = newParty;
                          });
                          Navigator.pop(ctx);
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              height: 380,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: loc?.searchCustomerHint ?? 'Search by name, phone or CNIC...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onChanged: (val) {
                      final q = val.toLowerCase().trim();
                      setDialogState(() {
                        filteredList = customers.where((c) {
                          final name = (c['name'] ?? '').toString().toLowerCase();
                          final phone = (c['phone'] ?? '').toString().toLowerCase();
                          final cnic = (c['cnic'] ?? '').toString().toLowerCase();
                          return name.contains(q) || phone.contains(q) || cnic.contains(q);
                        }).toList();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEEF2FF),
                      child: Icon(Icons.store, color: Color(0xFF4338CA), size: 20),
                    ),
                    title: Text(loc?.walkInCustomerCash ?? 'Walk-in Customer (Cash)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(
                      walkInDetails != null && walkInDetails!['name']?.isNotEmpty == true
                          ? '${walkInDetails!['name']} (${loc?.oneTimeDetailsAdded ?? 'One-Time Details Added'})'
                          : (loc?.defaultCashCounterCheckout ?? 'Default cash counter checkout'),
                      style: TextStyle(
                        fontSize: 11,
                        color: walkInDetails != null ? const Color(0xFF0D9488) : Colors.grey,
                        fontWeight: walkInDetails != null ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          icon: const Icon(Icons.badge_outlined, size: 15, color: Color(0xFF0D9488)),
                          label: Text(
                            walkInDetails != null
                                ? (loc?.editBillInfo ?? 'Edit Bill Info')
                                : (loc?.addBillInfo ?? '+ Add Bill Info'),
                            style: const TextStyle(fontSize: 11, color: Color(0xFF0D9488), fontWeight: FontWeight.bold),
                          ),
                          onPressed: () async {
                            final res = await WalkInCustomerDialog.show(ctx, initialDetails: walkInDetails);
                            if (res != null) {
                              setState(() {
                                walkInDetails = res.isEmpty ? null : res;
                                selectedCustomer = null;
                              });
                              Navigator.pop(ctx);
                            }
                          },
                        ),
                        if (selectedCustomer == null)
                          const Icon(Icons.check_circle, color: Color(0xFF0D9488), size: 20),
                      ],
                    ),
                    onTap: () {
                      setState(() => selectedCustomer = null);
                      Navigator.pop(ctx);
                    },
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: filteredList.isEmpty
                        ? Center(child: Text(loc?.noCustomersFound ?? 'No customers found', style: const TextStyle(color: Colors.grey)))
                        : ListView.separated(
                            itemCount: filteredList.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final c = filteredList[idx];
                              final isSelected = selectedCustomer?['id'] == c['id'];
                              final details = [
                                if (c['phone'] != null && c['phone'].toString().isNotEmpty) 'Ph: ${c['phone']}',
                                if (c['cnic'] != null && c['cnic'].toString().isNotEmpty) 'CNIC: ${c['cnic']}',
                                if (c['father_name'] != null && c['father_name'].toString().isNotEmpty) 'S/O: ${c['father_name']}',
                              ].join(' • ');

                              return ListTile(
                                dense: true,
                                title: Text(c['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                subtitle: details.isNotEmpty ? Text(details, style: const TextStyle(fontSize: 11, color: Colors.grey)) : null,
                                trailing: isSelected
                                    ? const Icon(Icons.check_circle, color: Color(0xFF0D9488), size: 20)
                                    : null,
                                onTap: () {
                                  setState(() => selectedCustomer = c);
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(loc?.close ?? 'Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showManualQuantityDialog(int index) async {

    if (index < 0 || index >= cart.length) return;

    final item = cart[index];

    final ctrl = TextEditingController(text: _PosCartItem.formatQty(item.quantity));

    final unit = item.activeUnit;

    final productName = item.product['name'] ?? 'Product';

    await showDialog(

      context: context,

      builder: (ctx) => AlertDialog(

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),

        title: Row(

          children: [

            const Icon(Icons.edit_note, color: Color(0xFF0D9488)),

            const SizedBox(width: 8),

            Expanded(

              child: Text(

                '${loc?.enterQuantityColon ?? 'Enter Quantity:'} $productName',

                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),

                overflow: TextOverflow.ellipsis,

              ),

            ),

          ],

        ),

        content: Column(

          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment: CrossAxisAlignment.start,

          children: [

            Text(

              '${loc?.enterQuantityInUnitDesc ?? 'Enter quantity in'} $unit:',

              style: const TextStyle(fontSize: 13, color: Colors.black54),

            ),

            const SizedBox(height: 12),

            TextField(

              controller: ctrl,

              autofocus: true,

              keyboardType: const TextInputType.numberWithOptions(decimal: true),

              inputFormatters: [

                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),

              ],

              decoration: InputDecoration(

                labelText: '${loc?.quantityToAdd ?? 'Quantity'} ($unit)',

                suffixText: unit,

                border: const OutlineInputBorder(),

                focusedBorder: const OutlineInputBorder(

                  borderSide: BorderSide(color: Color(0xFF0D9488), width: 2),

                ),

              ),

              onSubmitted: (val) {

                final parsed = double.tryParse(val.trim());

                if (parsed != null && parsed > 0) {

                  _updateItemQuantity(index, parsed);

                }

                Navigator.pop(ctx);

              },

            ),

            const SizedBox(height: 14),

            Text(

              loc?.quickPresetsColon ?? 'Quick Presets:',

              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54),

            ),

            const SizedBox(height: 6),

            Wrap(

              spacing: 6,

              runSpacing: 6,

              children: [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 5.0, 10.0].map((preset) {

                return ActionChip(

                  label: Text(_PosCartItem.formatQty(preset)),

                  backgroundColor: const Color(0xFFF0FDFA),

                  side: const BorderSide(color: Color(0xFF99F6E4)),

                  labelStyle: const TextStyle(

                    fontSize: 12,

                    fontWeight: FontWeight.bold,

                    color: Color(0xFF0F766E),

                  ),

                  onPressed: () {

                    ctrl.text = _PosCartItem.formatQty(preset);

                  },

                );

              }).toList(),

            ),

          ],

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx),

            child: Text(loc?.cancel ?? 'Cancel'),

          ),

          ElevatedButton(

            style: ElevatedButton.styleFrom(

              backgroundColor: const Color(0xFF0D9488),

              foregroundColor: Colors.white,

            ),

            onPressed: () {

              final parsed = double.tryParse(ctrl.text.trim());

              if (parsed != null && parsed > 0) {

                _updateItemQuantity(index, parsed);

              }

              Navigator.pop(ctx);

            },

            child: Text(loc?.apply ?? 'Apply'),

          ),

        ],

      ),

    );

    ctrl.dispose();

    _refocusBarcode();

  }

  Future<void> _showEditUnitPriceDialog(int index) async {
    if (index < 0 || index >= cart.length) return;
    final item = cart[index];
    final defaultPrice = _resolveProductRetailPrice(
      item.product,
      isSubUnit: item.sellInSubUnit,
    );
    final ctrl = TextEditingController(
      text: item.price % 1 == 0
          ? item.price.toInt().toString()
          : item.price.toStringAsFixed(2),
    );
    final unit = item.activeUnit;
    final productName = item.product['name'] ?? 'Product';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.price_change_outlined, color: Color(0xFF0D9488), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                loc?.editUnitPrice ?? 'Edit Unit Price',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                productName,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                '${loc?.catalogPriceColon ?? 'Catalog Price:'} Rs ${CurrencyFormatter.formatRaw(defaultPrice)} / $unit',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: InputDecoration(
                  labelText: '${loc?.unitPrice ?? 'Unit Price'} ($unit)',
                  prefixText: 'Rs ',
                  suffixText: '/ $unit',
                  border: const OutlineInputBorder(),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF0D9488), width: 2),
                  ),
                ),
                onTap: () {
                  ctrl.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: ctrl.text.length,
                  );
                },
                onSubmitted: (val) {
                  final parsed = double.tryParse(val.trim());
                  if (parsed != null && parsed >= 0) {
                    setState(() {
                      item.price = parsed;
                    });
                  }
                  Navigator.pop(ctx);
                  _refocusBarcode();
                },
              ),
              if (item.price != defaultPrice) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.refresh, size: 13, color: Color(0xFF0D9488)),
                    label: Text(
                      '${loc?.resetToCatalogPrice ?? 'Reset to Catalog Price'} (Rs ${CurrencyFormatter.formatRaw(defaultPrice)})',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF0D9488)),
                    ),
                    onPressed: () {
                      ctrl.text = defaultPrice % 1 == 0
                          ? defaultPrice.toInt().toString()
                          : defaultPrice.toStringAsFixed(2);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc?.cancel ?? 'Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.check, size: 16),
            label: Text(loc?.applyPrice ?? 'Apply Price'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final parsed = double.tryParse(ctrl.text.trim());
              if (parsed != null && parsed >= 0) {
                setState(() {
                  item.price = parsed;
                });
              }
              Navigator.pop(ctx);
              _refocusBarcode();
            },
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showCatalogProductQuantityDialog(Map<String, dynamic> product) async {

    final ctrl = TextEditingController(text: '1');

    final unit = product['unit'] ?? 'Unit';

    final productName = product['name'] ?? 'Product';

    await showDialog(

      context: context,

      builder: (ctx) => AlertDialog(

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),

        title: Row(

          children: [

            const Icon(Icons.add_shopping_cart, color: Color(0xFF0D9488)),

            const SizedBox(width: 8),

            Expanded(

              child: Text(

                '${loc?.addToCartColon ?? 'Add to Cart:'} $productName',

                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),

                overflow: TextOverflow.ellipsis,

              ),

            ),

          ],

        ),

        content: Column(

          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment: CrossAxisAlignment.start,

          children: [

            Text(

              '${loc?.enterQuantityInUnitDesc ?? 'Enter quantity in'} $unit:',

              style: const TextStyle(fontSize: 13, color: Colors.black54),

            ),

            const SizedBox(height: 12),

            TextField(

              controller: ctrl,

              autofocus: true,

              keyboardType: const TextInputType.numberWithOptions(decimal: true),

              inputFormatters: [

                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),

              ],

              decoration: InputDecoration(

                labelText: '${loc?.quantityToAdd ?? 'Quantity'} ($unit)',

                suffixText: unit.toString(),

                border: const OutlineInputBorder(),

                focusedBorder: const OutlineInputBorder(

                  borderSide: BorderSide(color: Color(0xFF0D9488), width: 2),

                ),

              ),

              onSubmitted: (val) {

                final parsed = double.tryParse(val.trim());

                if (parsed != null && parsed > 0) {

                  _addToCart(product, quantity: parsed);

                }

                Navigator.pop(ctx);

              },

            ),

            const SizedBox(height: 14),

            Text(

              loc?.quickPresetsColon ?? 'Quick Presets:',

              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54),

            ),

            const SizedBox(height: 6),

            Wrap(

              spacing: 6,

              runSpacing: 6,

              children: [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 5.0, 10.0].map((preset) {

                return ActionChip(

                  label: Text(_PosCartItem.formatQty(preset)),

                  backgroundColor: const Color(0xFFF0FDFA),

                  side: const BorderSide(color: Color(0xFF99F6E4)),

                  labelStyle: const TextStyle(

                    fontSize: 12,

                    fontWeight: FontWeight.bold,

                    color: Color(0xFF0F766E),

                  ),

                  onPressed: () {

                    ctrl.text = _PosCartItem.formatQty(preset);

                  },

                );

              }).toList(),

            ),

          ],

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx),

            child: Text(loc?.cancel ?? 'Cancel'),

          ),

          ElevatedButton(

            style: ElevatedButton.styleFrom(

              backgroundColor: const Color(0xFF0D9488),

              foregroundColor: Colors.white,

            ),

            onPressed: () {

              final parsed = double.tryParse(ctrl.text.trim());

              if (parsed != null && parsed > 0) {

                _addToCart(product, quantity: parsed);

              }

              Navigator.pop(ctx);

            },

            child: Text(loc?.addToCart ?? 'Add to Cart'),

          ),

        ],

      ),

    );

    ctrl.dispose();

    _refocusBarcode();

  }

  void _clearCart() {

    if (cart.isEmpty) return;

    showDialog(

      context: context,

      builder: (_) => AlertDialog(

        title: Text(loc?.clearCartQuestion ?? 'Clear Cart?'),

        content: Text(loc?.clearCartConfirm ?? 'Are you sure you want to discard all items in the current cart?'),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(context),

            child: Text(loc?.cancel ?? 'Cancel'),

          ),

          ElevatedButton(

            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),

            onPressed: () {

              Navigator.pop(context);

              setState(() {

                for (final item in cart) {

                  item.dispose();

                }

                cart.clear();
      selectedCustomer = null;

                discountCtrl.text = '0';

                cashReceivedCtrl.clear();

              });

              _refocusBarcode();

            },

            child: Text(loc?.clearAll ?? 'Clear All', style: const TextStyle(color: Colors.white)),

          ),

        ],

      ),

    );

  }

  double get subtotal => cart.fold(0.0, (sum, item) => sum + item.total);

  double get calculatedDiscount {

    final d = double.tryParse(discountCtrl.text.trim()) ?? 0.0;

    if (d <= 0) return 0.0;

    if (isDiscountPercent) {

      return (subtotal * d) / 100.0;

    }

    return d;

  }

  double get grandTotal {

    final total = subtotal - calculatedDiscount;

    return total > 0 ? total : 0.0;

  }

  double get cashReceived {

    final val = double.tryParse(cashReceivedCtrl.text.trim());

    return val ?? 0.0;

  }

  double get changeDue {

    if (cashReceived <= 0) return 0.0;

    final diff = cashReceived - grandTotal;

    return diff > 0 ? diff : 0.0;

  }

  Future<void> _completeCheckout({_CheckoutPrintMode printMode = _CheckoutPrintMode.none}) async {

    if (cart.isEmpty) {

      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(content: Text(loc?.cartIsEmpty ?? 'Cart is empty. Add products before checking out.')),

      );

      return;

    }

    walkInCustomer ??= await PartyDao.getOrCreateWalkInCustomer(currentBusinessId);

    final billNo = billNoCtrl.text.trim();

    if (billNo.isEmpty) {

      if (mounted) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(content: Text(loc?.invoiceBillRequired ?? 'Invoice/Bill number is required.')),

        );

      }

      return;

    }

    setState(() {
      isSaving = true;
      _activePrintMode = printMode;
    });

    try {

      final activeCustomer = selectedCustomer ?? walkInCustomer!;
      final itemsInput = cart.map((item) {
        String? customAttrsJson;
        if (item.customFieldValues.isNotEmpty) {
          customAttrsJson = jsonEncode(item.customFieldValues);
        }
        return TransactionItemInput(
          productId: item.product['id'] as int,
          saleQty: item.quantity,
          baseQty: item.baseQuantity,
          price: item.price,
          saleUnit: item.activeUnit,
          baseUnit: item.baseUnit,
          serialNo: item.serialNo,
          customAttributes: customAttrsJson,
        );
      }).toList();

      final paidAmount = grandTotal; // Retail counter sales are paid in full on spot

      final activeSalesman = activeUser?['name']?.toString() ?? 'Counter Cashier';

      final txId = await TransactionService.createTransaction(

        businessId: currentBusinessId,

        flow: CashFlow.cashIn,

        paymentType: selectedPaymentType,

        partyId: activeCustomer['id'] as int,

        billNo: billNo,

        items: itemsInput,

        charges: [],

        paidAmount: paidAmount,

        paymentDate: DateTime.now(),

        isReservedSale: InvoiceTemplateConfig.showReserveStock && isReservedSale,

        discount: calculatedDiscount,

        discountPercent: isDiscountPercent ? (double.tryParse(discountCtrl.text.trim()) ?? 0.0) : 0.0,

        salesman: activeSalesman,

        saleChannel: 'RETAIL',

        customerDetails: (selectedCustomer == null && walkInDetails != null && walkInDetails!.isNotEmpty)
            ? jsonEncode(walkInDetails)
            : null,

      );

      // Print receipt or normal invoice if requested

      if (printMode != _CheckoutPrintMode.none && mounted) {

        try {

          final txDetails = await TransactionDao.getTransactionWithItems(txId);

          final printParty = Map<String, dynamic>.from(activeCustomer);
          if (selectedCustomer == null && walkInDetails != null) {
            if (walkInDetails!['name']?.isNotEmpty == true) printParty['name'] = walkInDetails!['name'];
            if (walkInDetails!['father_name']?.isNotEmpty == true) printParty['father_name'] = walkInDetails!['father_name'];
            if (walkInDetails!['cnic']?.isNotEmpty == true) printParty['cnic'] = walkInDetails!['cnic'];
            if (walkInDetails!['phone']?.isNotEmpty == true) printParty['phone'] = walkInDetails!['phone'];
            if (walkInDetails!['address']?.isNotEmpty == true) printParty['address'] = walkInDetails!['address'];
          }

          final itemsList = List<Map<String, dynamic>>.from(txDetails['items'] ?? []);

          if (printMode == _CheckoutPrintMode.thermal) {
            await PdfService.generateThermalInvoicePdf(
              party: printParty,
              invoice: txDetails,
              items: itemsList,
              context: context,
            );
          } else if (printMode == _CheckoutPrintMode.normal) {
            await PdfService.generateInvoicePdf(
              party: printParty,
              invoice: txDetails,
              items: itemsList,
              share: false,
              context: context,
            );
          }

        } catch (printErr) {

          debugPrint('Receipt/Invoice print error: $printErr');

        }

      }

      if (mounted) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(

            content: Text('${loc?.saleBillCompletedSuccess ?? 'Sale bill completed successfully!'} #$billNo (PKR ${CurrencyFormatter.formatRaw(grandTotal)})'),

            backgroundColor: const Color(0xFF059669),

          ),

        );

      }

      // Reset cart and reload stats

      setState(() {

        for (final item in cart) {

          item.dispose();

        }

        cart.clear();

        walkInDetails = null;
        isReservedSale = false;

        discountCtrl.text = '0';

        cashReceivedCtrl.clear();

      });

      await _loadDailyCounterStats();

      billNoCtrl.text = await TransactionDao.getNextSaleBillNo(currentBusinessId);

      allProducts = await ProductDao.getAll(businessId: currentBusinessId);

      _onSearchChanged(barcodeSearchCtrl.text);

    } catch (e) {

      if (mounted) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(content: Text('${loc?.failedToCompleteSale ?? 'Failed to complete sale:'} $e'), backgroundColor: Colors.red),

        );

      }

    } finally {

      if (mounted) {
        setState(() {
          isSaving = false;
          _activePrintMode = null;
        });
      }

      _refocusBarcode();

    }

  }

  void _showDailyStatsDialog() {

    showDialog(

      context: context,

      builder: (_) => AlertDialog(

        title: Row(

          children: [

            const Icon(Icons.query_stats, color: Color(0xFF0D9488)),

            const SizedBox(width: 8),

            Text(loc?.todaysRetailRegister ?? "Today's Retail Register"),

          ],

        ),

        content: Column(

          mainAxisSize: MainAxisSize.min,

          children: [

            ListTile(

              leading: const CircleAvatar(

                backgroundColor: Color(0xFFE0F2FE),

                child: Icon(Icons.receipt_long, color: Color(0xFF0284C7)),

              ),

              title: Text(loc?.totalInvoicesCompleted ?? 'Total Invoices Completed'),

              trailing: Text(

                '$todaysBillCount',

                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),

              ),

            ),

            const Divider(),

            ListTile(

              leading: const CircleAvatar(

                backgroundColor: Color(0xFFDCFCE7),

                child: Icon(Icons.monetization_on, color: Color(0xFF16A34A)),

              ),

              title: Text(loc?.totalCashCounterRevenue ?? 'Total Cash Counter Revenue'),

              trailing: Text(

                'Rs ${CurrencyFormatter.formatRaw(todaysRetailSales)}',

                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF16A34A)),

              ),

            ),

          ],

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(context),

            child: Text(loc?.close ?? 'Close'),

          ),

        ],

      ),

    );

  }

  @override

  Widget build(BuildContext context) {

    final isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(

      backgroundColor: const Color(0xFFF3F4F6),

      appBar: isDesktop ? null : _buildPosAppBar(context),

      drawer: isDesktop

          ? null

          : const Drawer(child: Sidebar(activeRoute: '/pos')),

      body: isLoading

          ? const Center(child: CircularProgressIndicator())

          : Row(

              children: [

                if (isDesktop) const Sidebar(activeRoute: '/pos'),

                Expanded(

                  child: Column(

                    children: [

                      if (isDesktop) _buildPosHeader(context),

                      Expanded(

                        child: isDesktop

                            ? Row(

                                children: [

                                  // Left: Catalog & Barcode Scanner (60%)

                                  Expanded(

                                    flex: 6,

                                    child: _buildCatalogSection(),

                                  ),

                                  const VerticalDivider(width: 1, color: Color(0xFFE5E7EB)),

                                  // Right: Cart & Checkout (40%)

                                  Expanded(

                                    flex: 4,

                                    child: _buildCartCheckoutSection(),

                                  ),

                                ],

                              )

                            : DefaultTabController(

                                length: 2,

                                child: Column(

                                  children: [

                                    Container(

                                      color: Colors.white,

                                      child: TabBar(

                                        labelColor: const Color(0xFF0D9488),

                                        unselectedLabelColor: Colors.grey,

                                        indicatorColor: const Color(0xFF0D9488),

                                        tabs: [

                                          Tab(icon: const Icon(Icons.grid_view), text: loc?.products ?? 'Products'),

                                          Tab(

                                            icon: Badge(

                                              label: Text('${cart.length}'),

                                              isLabelVisible: cart.isNotEmpty,

                                              child: const Icon(Icons.shopping_cart),

                                            ),

                                            text: '${loc?.cartWithCount ?? 'Cart'} (${CurrencyFormatter.formatRaw(grandTotal)})',

                                          ),

                                        ],

                                      ),

                                    ),

                                    Expanded(

                                      child: TabBarView(

                                        children: [

                                          _buildCatalogSection(),

                                          _buildCartCheckoutSection(),

                                        ],

                                      ),

                                    ),

                                  ],

                                ),

                              ),

                      ),

                    ],

                  ),

                ),

              ],

            ),

    );

  }

  Widget _buildPosHeader(BuildContext context) {

    return Container(

      height: 56,

      padding: const EdgeInsets.symmetric(horizontal: 16),

      decoration: const BoxDecoration(

        color: Colors.white,

        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1)),

      ),

      child: Row(

        children: [

          Container(

            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),

            decoration: BoxDecoration(

              color: const Color(0xFF0D9488).withValues(alpha: 0.1),

              borderRadius: BorderRadius.circular(6),

              border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),

            ),

            child: Row(

              mainAxisSize: MainAxisSize.min,

              children: [

                const Icon(Icons.point_of_sale, size: 18, color: Color(0xFF0D9488)),

                const SizedBox(width: 6),

                Text(

                  loc?.retailPos ?? 'RETAIL POS',

                  style: const TextStyle(

                    fontSize: 13,

                    fontWeight: FontWeight.w800,

                    letterSpacing: 0.5,

                    color: Color(0xFF0D9488),

                  ),

                ),

              ],

            ),

          ),

          const SizedBox(width: 12),

          Text(

            '${loc?.billNo ?? 'Bill'} #${billNoCtrl.text}',

            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),

          ),

          const Spacer(),

          IconButton(

            tooltip: loc?.todaysCounterSummary ?? "Today's Counter Summary",

            icon: const Icon(Icons.analytics_outlined, color: Color(0xFF0D9488)),

            onPressed: _showDailyStatsDialog,

          ),

          IconButton(

            tooltip: loc?.refreshProducts ?? 'Refresh Products',

            icon: const Icon(Icons.refresh, color: Colors.black54),

            onPressed: _loadInitialData,

          ),

          const SizedBox(width: 8),

        ],

      ),

    );

  }

  PreferredSizeWidget _buildPosAppBar(BuildContext context) {

    return AppBar(

      backgroundColor: Colors.white,

      foregroundColor: const Color(0xFF0D9488),

      iconTheme: const IconThemeData(color: Color(0xFF0D9488)),

      elevation: 0.5,

      titleSpacing: 0,

      title: Row(

        children: [

          Container(

            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

            decoration: BoxDecoration(

              color: const Color(0xFF0D9488).withValues(alpha: 0.1),

              borderRadius: BorderRadius.circular(6),

              border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),

            ),

            child: Row(

              mainAxisSize: MainAxisSize.min,

              children: [

                const Icon(Icons.point_of_sale, size: 18, color: Color(0xFF0D9488)),

                const SizedBox(width: 6),

                Text(

                  loc?.retailPos ?? 'RETAIL POS',

                  style: const TextStyle(

                    fontSize: 13,

                    fontWeight: FontWeight.w800,

                    letterSpacing: 0.5,

                    color: Color(0xFF0D9488),

                  ),

                ),

              ],

            ),

          ),

          const SizedBox(width: 8),

          Flexible(

            child: Text(

              '${loc?.billNo ?? 'Bill'} #${billNoCtrl.text}',

              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),

              overflow: TextOverflow.ellipsis,

            ),

          ),

        ],

      ),

      actions: [

        IconButton(

          tooltip: loc?.todaysCounterSummary ?? "Today's Counter Summary",

          icon: const Icon(Icons.analytics_outlined, color: Color(0xFF0D9488)),

          onPressed: _showDailyStatsDialog,

        ),

        IconButton(

          tooltip: loc?.refreshProducts ?? 'Refresh Products',

          icon: const Icon(Icons.refresh, color: Colors.black54),

          onPressed: _loadInitialData,

        ),

        const SizedBox(width: 8),

      ],

    );

  }

  Widget _buildCatalogSection() {

    return Container(

      color: const Color(0xFFF9FAFB),

      padding: const EdgeInsets.all(12),

      child: Column(

        children: [

          // Barcode & Quick Search Bar

          Row(

            children: [

              Expanded(

                child: Container(

                  decoration: BoxDecoration(

                    color: Colors.white,

                    borderRadius: BorderRadius.circular(10),

                    border: Border.all(color: const Color(0xFFD1D5DB)),

                    boxShadow: [

                      BoxShadow(

                        color: Colors.black.withValues(alpha: 0.03),

                        blurRadius: 4,

                        offset: const Offset(0, 2),

                      ),

                    ],

                  ),

                  child: TextField(

                    controller: barcodeSearchCtrl,

                    focusNode: barcodeFocusNode,

                    decoration: InputDecoration(

                      hintText: loc?.scanBarcodeOrSearchProduct ?? 'Scan Barcode or Search Product Name...',

                      prefixIcon: const Icon(Icons.qr_code_scanner, color: Color(0xFF0D9488)),

                      suffixIcon: barcodeSearchCtrl.text.isNotEmpty

                          ? IconButton(

                              icon: const Icon(Icons.clear, size: 18),

                              onPressed: () {

                                barcodeSearchCtrl.clear();

                                _onSearchChanged('');

                              },

                            )

                          : null,

                      border: InputBorder.none,

                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),

                    ),

                    onChanged: _onSearchChanged,

                    onSubmitted: _handleBarcodeSubmitted,

                  ),

                ),

              ),

            ],

          ),

          const SizedBox(height: 12),

          // Catalog Grid

          Expanded(

            child: filteredProducts.isEmpty

                ? Center(

                    child: Column(

                      mainAxisSize: MainAxisSize.min,

                      children: [

                        const Icon(Icons.search_off, size: 48, color: Colors.grey),

                        const SizedBox(height: 8),

                        Text(loc?.noProductsMatchingSearch ?? 'No products found matching your search.'),

                      ],

                    ),

                  )

                : LayoutBuilder(

                    builder: (context, constraints) {

                      final crossAxisCount = (constraints.maxWidth / 160).floor().clamp(2, 6);

                      return GridView.builder(

                        itemCount: filteredProducts.length,

                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(

                          crossAxisCount: crossAxisCount,

                          childAspectRatio: 0.85,

                          crossAxisSpacing: 10,

                          mainAxisSpacing: 10,

                        ),

                        itemBuilder: (context, index) {

                          final p = filteredProducts[index];

                          final stock = (p['stock'] as num?)?.toDouble() ?? 0.0;

                          final isOutOfStock = stock <= 0;

                          final retailPrice = _resolveProductRetailPrice(p);

                          final hasSubUnit = p['is_sub_unit_enabled'] == 1 &&

                              p['sub_unit'] != null &&

                              p['sub_unit'].toString().isNotEmpty;

                          return InkWell(

                            onTap: () => _addToCart(p),

                            onLongPress: () => _showCatalogProductQuantityDialog(p),

                            borderRadius: BorderRadius.circular(10),

                            child: Container(

                              decoration: BoxDecoration(

                                color: Colors.white,

                                borderRadius: BorderRadius.circular(10),

                                border: Border.all(

                                  color: isOutOfStock

                                      ? Colors.red.withValues(alpha: 0.3)

                                      : const Color(0xFFE5E7EB),

                                ),

                                boxShadow: [

                                  BoxShadow(

                                    color: Colors.black.withValues(alpha: 0.02),

                                    blurRadius: 4,

                                    offset: const Offset(0, 1),

                                  ),

                                ],

                              ),

                              padding: const EdgeInsets.all(10),

                              child: Column(

                                crossAxisAlignment: CrossAxisAlignment.start,

                                children: [

                                  // Stock indicator pill

                                  Row(

                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                                    children: [

                                      Container(

                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),

                                        decoration: BoxDecoration(

                                          color: isOutOfStock ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),

                                          borderRadius: BorderRadius.circular(4),

                                        ),

                                        child: Text(

                                          isOutOfStock ? 'No Stock' : StockFormatter.format(stock, p['unit'] ?? ''),

                                          style: TextStyle(

                                            fontSize: 10,

                                            fontWeight: FontWeight.w700,

                                            color: isOutOfStock ? const Color(0xFFDC2626) : const Color(0xFF16A34A),

                                          ),

                                        ),

                                      ),

                                      if (hasSubUnit)

                                        const Icon(Icons.swap_horiz, size: 14, color: Colors.blueGrey),

                                    ],

                                  ),

                                  const Spacer(),

                                  Text(

                                    p['name'] ?? '',

                                    maxLines: 2,

                                    overflow: TextOverflow.ellipsis,

                                    style: const TextStyle(

                                      fontWeight: FontWeight.bold,

                                      fontSize: 13,

                                      color: Colors.black87,

                                    ),

                                  ),

                                  const SizedBox(height: 4),

                                  Text(

                                    'Rs ${CurrencyFormatter.formatRaw(retailPrice)}',

                                    style: const TextStyle(

                                      fontSize: 14,

                                      fontWeight: FontWeight.w800,

                                      color: Color(0xFF0D9488),

                                    ),

                                  ),

                                  Text(

                                    'per ${p['unit'] ?? 'Unit'}',

                                    style: const TextStyle(fontSize: 10, color: Colors.grey),

                                  ),

                                ],

                              ),

                            ),

                          );

                        },

                      );

                    },

                  ),

          ),

        ],

      ),

    );

  }

  Widget _buildCartCheckoutSection() {

    return Container(

      color: Colors.white,

      child: Column(

        children: [

          // Header

          Container(

            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),

            decoration: const BoxDecoration(

              border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),

            ),

            child: Row(

              mainAxisAlignment: MainAxisAlignment.spaceBetween,

              children: [

                Row(

                  children: [

                    const Icon(Icons.shopping_cart, size: 20, color: Color(0xFF0D9488)),

                    const SizedBox(width: 8),

                    Text(

                      '${loc?.cartItems ?? 'Cart Items'} (${cart.length})',

                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),

                    ),

                  ],

                ),

                if (cart.isNotEmpty)

                  TextButton.icon(

                    onPressed: _clearCart,

                    icon: const Icon(Icons.delete_sweep, size: 16, color: Colors.red),

                    label: Text(loc?.clearBtn ?? 'Clear', style: const TextStyle(color: Colors.red, fontSize: 12)),

                  ),

              ],

            ),

          ),

                    // Customer Allocation Chip
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: _showCustomerSelectOrAddDialog,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (selectedCustomer != null || walkInDetails != null)
                        ? const Color(0xFFF0FDFA)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (selectedCustomer != null || walkInDetails != null)
                          ? const Color(0xFF0D9488)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selectedCustomer != null
                            ? Icons.person
                            : (walkInDetails != null ? Icons.badge_outlined : Icons.store),
                        size: 18,
                        color: (selectedCustomer != null || walkInDetails != null)
                            ? const Color(0xFF0D9488)
                            : Colors.blueGrey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedCustomer != null
                                  ? '${selectedCustomer!['name']}'
                                  : (walkInDetails != null && walkInDetails!['name']?.isNotEmpty == true
                                      ? '${walkInDetails!['name']} (${loc?.walkInBill ?? 'Walk-in Bill'})'
                                      : 'Walk-in Customer (Cash)'),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (selectedCustomer != null)
                              Text(
                                [
                                  if (selectedCustomer!['phone'] != null && selectedCustomer!['phone'].toString().isNotEmpty)
                                    selectedCustomer!['phone'],
                                  if (selectedCustomer!['cnic'] != null && selectedCustomer!['cnic'].toString().isNotEmpty)
                                    'CNIC: ${selectedCustomer!['cnic']}',
                                ].join(' | '),
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                                overflow: TextOverflow.ellipsis,
                              )
                            else if (walkInDetails != null)
                              Text(
                                [
                                  if (walkInDetails!['father_name']?.isNotEmpty == true) 'S/O: ${walkInDetails!['father_name']}',
                                  if (walkInDetails!['cnic']?.isNotEmpty == true) 'CNIC: ${walkInDetails!['cnic']}',
                                  if (walkInDetails!['phone']?.isNotEmpty == true) 'Ph: ${walkInDetails!['phone']}',
                                ].join(' | '),
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      if (selectedCustomer == null && walkInDetails != null) ...[
                        InkWell(
                          onTap: () async {
                            final res = await WalkInCustomerDialog.show(context, initialDetails: walkInDetails);
                            if (res != null) {
                              setState(() {
                                walkInDetails = res.isEmpty ? null : res;
                              });
                            }
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Text(
                              'Edit',
                              style: TextStyle(fontSize: 11, color: Color(0xFF0D9488), fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => setState(() => walkInDetails = null),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Icon(Icons.close, size: 14, color: Colors.grey),
                          ),
                        ),
                      ] else ...[
                        Text(
                          selectedCustomer == null ? (loc?.changeCustomer ?? 'Change') : (loc?.edit ?? 'Edit'),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF0D9488), fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (selectedCustomer == null && walkInDetails == null)
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 14, bottom: 4),
                  child: InkWell(
                    onTap: () async {
                      final res = await WalkInCustomerDialog.show(context);
                      if (res != null && res.isNotEmpty) {
                        setState(() {
                          walkInDetails = res;
                        });
                      }
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.badge_outlined, size: 13, color: Color(0xFF0D9488)),
                        const SizedBox(width: 4),
                        Text(
                          loc?.addWalkInDetailsForBill ?? '+ Add Walk-in Details (CNIC, S/O for Bill)',
                          style: const TextStyle(fontSize: 10, color: Color(0xFF0D9488), fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              if (InvoiceTemplateConfig.showReserveStock)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      loc?.reserveProduct ?? 'Reserve product (deliver later)',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    value: isReservedSale,
                    onChanged: (val) => setState(() => isReservedSale = val),
                    activeThumbColor: const Color(0xFF0D9488),
                  ),
                ),
            ],
          ),

// Items List

          Expanded(

            child: cart.isEmpty

                ? Center(

                    child: Column(

                      mainAxisSize: MainAxisSize.min,

                      children: [

                        const Icon(Icons.add_shopping_cart, size: 48, color: Colors.grey),

                        const SizedBox(height: 8),

                        Text(loc?.scanBarcodeOrTapProductDesc ?? 'Scan barcode or tap a product to add to cart'),

                      ],

                    ),

                  )

                : ListView.separated(

                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

                    itemCount: cart.length,

                    separatorBuilder: (_, __) => const Divider(height: 12),

                    itemBuilder: (context, i) {

                      final item = cart[i];

                      return Row(

                        crossAxisAlignment: CrossAxisAlignment.center,

                        children: [

                          Expanded(

                            child: Column(

                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [

                                Text(

                                  item.product['name'] ?? '',

                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),

                                  maxLines: 1,

                                  overflow: TextOverflow.ellipsis,

                                ),

                                const SizedBox(height: 2),

                                if (item.isSubUnitEnabled)

                                  InkWell(

                                    onTap: () => _toggleSubUnit(i, !item.sellInSubUnit),

                                    child: Container(

                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),

                                      decoration: BoxDecoration(

                                        color: const Color(0xFFEEF2FF),

                                        borderRadius: BorderRadius.circular(4),

                                        border: Border.all(color: const Color(0xFFC7D2FE)),

                                      ),

                                      child: Text(

                                        '${loc?.unitTapToToggle ?? 'Unit: (Tap to toggle)'} ${item.activeUnit}',

                                        style: const TextStyle(fontSize: 10, color: Color(0xFF4338CA)),

                                      ),

                                    ),

                                  )

                                else

                                  Text(

                                    '${loc?.unit ?? 'Unit'}: ${item.baseUnit}',

                                    style: const TextStyle(fontSize: 11, color: Colors.grey),

                                  ),

                                const SizedBox(height: 2),

                                InkWell(
                                  onTap: () => _showEditUnitPriceDialog(i),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 2),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Rs ${CurrencyFormatter.formatRaw(item.price)} ${loc?.eachItem ?? 'each'}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF0D9488),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: const Icon(
                                            Icons.edit_outlined,
                                            size: 10,
                                            color: Color(0xFF0D9488),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                if (saleCustomFields.isNotEmpty || (item.serialNo != null && item.serialNo!.isNotEmpty)) ...[
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () => _showImeiDialog(i),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: item.serialNo != null && item.serialNo!.isNotEmpty
                                            ? const Color(0xFFF0FDF4)
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: item.serialNo != null && item.serialNo!.isNotEmpty
                                              ? const Color(0xFF86EFAC)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            item.serialNo != null && item.serialNo!.isNotEmpty
                                                ? Icons.check_circle_outline
                                                : Icons.add_circle_outline,
                                            size: 11,
                                            color: item.serialNo != null && item.serialNo!.isNotEmpty
                                                ? const Color(0xFF16A34A)
                                                : Colors.blueGrey,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              item.serialNo != null && item.serialNo!.isNotEmpty
                                                  ? item.serialNo!
                                                  : (saleCustomFields.length == 1
                                                      ? '+ Add ${saleCustomFields.first['name']}'
                                                      : (loc?.addDetails ?? '+ Add Details')),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: item.serialNo != null && item.serialNo!.isNotEmpty
                                                    ? const Color(0xFF16A34A)
                                                    : Colors.blueGrey.shade800,
                                              ),
                                            ),
                                          ),
                                          if (item.serialNo != null && item.serialNo!.isNotEmpty) ...[
                                            const SizedBox(width: 4),
                                            InkWell(
                                              onTap: () {
                                                setState(() {
                                                  item.serialNo = null;
                                                  item.modelNote = null;
                                                  item.customFieldValues.clear();
                                                });
                                              },
                                              child: const Icon(Icons.close, size: 12, color: Colors.grey),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                              ],

                            ),

                          ),

                          // Quantity Stepper & Manual Entry

                          Row(

                            mainAxisSize: MainAxisSize.min,

                            children: [

                              IconButton(

                                icon: const Icon(Icons.remove_circle_outline, size: 20),

                                onPressed: () {

                                  if (item.quantity <= 1.0) {

                                    _updateItemQuantity(i, 0);

                                  } else {

                                    _updateItemQuantity(i, item.quantity - 1.0);

                                  }

                                },

                                color: Colors.red.shade400,

                                padding: EdgeInsets.zero,

                                constraints: const BoxConstraints(),

                                tooltip: loc?.decreaseQtyTooltip ?? 'Decrease (removes if <= 1)',

                              ),

                              Tooltip(

                                message: loc?.typeQuantityTooltip ?? 'Type quantity manually or click edit for presets',

                                child: Container(

                                  width: 56,

                                  height: 32,

                                  margin: const EdgeInsets.symmetric(horizontal: 4),

                                  decoration: BoxDecoration(

                                    color: Colors.white,

                                    borderRadius: BorderRadius.circular(6),

                                    border: Border.all(

                                      color: const Color(0xFF0D9488).withValues(alpha: 0.6),

                                      width: 1.2,

                                    ),

                                  ),

                                  alignment: Alignment.center,

                                  child: TextField(

                                    controller: item.qtyController,

                                    focusNode: item.qtyFocusNode,

                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),

                                    inputFormatters: [

                                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),

                                    ],

                                    textAlign: TextAlign.center,

                                    style: const TextStyle(

                                      fontWeight: FontWeight.bold,

                                      fontSize: 13,

                                      color: Colors.black87,

                                    ),

                                    decoration: const InputDecoration(

                                      isDense: true,

                                      contentPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 6),

                                      border: InputBorder.none,

                                    ),

                                    onTap: () {

                                      item.qtyController.selection = TextSelection(

                                        baseOffset: 0,

                                        extentOffset: item.qtyController.text.length,

                                      );

                                    },

                                    onChanged: (val) {

                                      final parsed = double.tryParse(val.trim());

                                      if (parsed != null && parsed > 0) {

                                        setState(() {

                                          item.quantity = parsed;

                                        });

                                      }

                                    },

                                    onSubmitted: (val) {

                                      final parsed = double.tryParse(val.trim());

                                      if (parsed == null || parsed <= 0) {

                                        _updateItemQuantity(i, item.quantity);

                                      } else {

                                        _updateItemQuantity(i, parsed);

                                      }

                                      _refocusBarcode();

                                    },

                                  ),

                                ),

                              ),

                              IconButton(

                                icon: const Icon(Icons.add_circle_outline, size: 20),

                                onPressed: () => _updateItemQuantity(i, item.quantity + 1.0),

                                color: const Color(0xFF0D9488),

                                padding: EdgeInsets.zero,

                                constraints: const BoxConstraints(),

                                tooltip: loc?.increaseQtyTooltip ?? 'Increase quantity by 1',

                              ),

                              IconButton(

                                icon: const Icon(Icons.edit_note, size: 18),

                                onPressed: () => _showManualQuantityDialog(i),

                                color: Colors.blueGrey.shade600,

                                padding: const EdgeInsets.only(left: 2),

                                constraints: const BoxConstraints(),

                                tooltip: loc?.customQtyPresetsTooltip ?? 'Enter custom quantity & presets',

                              ),
                              IconButton(
                                icon: const Icon(Icons.price_change_outlined, size: 17),
                                onPressed: () => _showEditUnitPriceDialog(i),
                                color: const Color(0xFF0D9488),
                                padding: const EdgeInsets.only(left: 2),
                                constraints: const BoxConstraints(),
                                tooltip: loc?.editUnitPriceTooltip ?? 'Edit unit price',
                              ),

                            ],

                          ),

                          const SizedBox(width: 12),

                          // Line Total

                          SizedBox(

                            width: 75,

                            child: Text(

                              'Rs ${CurrencyFormatter.formatRaw(item.total)}',

                              textAlign: TextAlign.right,

                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),

                            ),

                          ),

                          IconButton(

                            icon: const Icon(Icons.close, size: 16, color: Colors.grey),

                            onPressed: () => _removeFromCart(i),

                            padding: const EdgeInsets.only(left: 6),

                            constraints: const BoxConstraints(),

                          ),

                        ],

                      );

                    },

                  ),

          ),

          // Summary & Payment Section

          _buildPaymentDrawer(),

        ],

      ),

    );

  }

  Widget _buildPaymentDrawer() {

    return Container(

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(

        color: const Color(0xFFF9FAFB),

        border: const Border(top: BorderSide(color: Color(0xFFE5E7EB))),

        boxShadow: [

          BoxShadow(

            color: Colors.black.withValues(alpha: 0.05),

            blurRadius: 10,

            offset: const Offset(0, -3),

          ),

        ],

      ),

      child: Column(

        mainAxisSize: MainAxisSize.min,

        children: [

          // Subtotal & Discount row

          Row(

            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [

              Text(loc?.subtotalColon ?? 'Subtotal:', style: const TextStyle(color: Colors.grey, fontSize: 13)),

              Text('Rs ${CurrencyFormatter.formatRaw(subtotal)}', style: const TextStyle(fontWeight: FontWeight.bold)),

            ],

          ),

          const SizedBox(height: 6),

          Row(

            children: [

              Text(loc?.discountColon ?? 'Discount:', style: const TextStyle(color: Colors.grey, fontSize: 13)),

              const Spacer(),

              InkWell(

                onTap: () {

                  setState(() => isDiscountPercent = !isDiscountPercent);

                },

                child: Container(

                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),

                  decoration: BoxDecoration(

                    color: Colors.grey.shade200,

                    borderRadius: BorderRadius.circular(4),

                  ),

                  child: Text(

                    isDiscountPercent ? '%' : 'Rs',

                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),

                  ),

                ),

              ),

              const SizedBox(width: 8),

              SizedBox(

                width: 70,

                height: 28,

                child: TextField(

                  controller: discountCtrl,

                  keyboardType: TextInputType.number,

                  textAlign: TextAlign.right,

                  style: const TextStyle(fontSize: 12),

                  decoration: const InputDecoration(

                    isDense: true,

                    contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),

                    border: OutlineInputBorder(),

                  ),

                  onChanged: (_) => setState(() {}),

                ),

              ),

            ],

          ),

          const Divider(height: 16),

          // Grand Total

          Row(

            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: [

              Text(loc?.totalPayableColon ?? 'TOTAL PAYABLE:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),

              Text(

                'Rs ${CurrencyFormatter.formatRaw(grandTotal)}',

                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Color(0xFF0D9488)),

              ),

            ],

          ),

          const SizedBox(height: 10),

          // Cash Tender Shortcuts & Change Return

          Row(

            children: [

              Expanded(

                child: SizedBox(

                  height: 36,

                  child: TextField(

                    controller: cashReceivedCtrl,

                    keyboardType: TextInputType.number,

                    decoration: InputDecoration(

                      labelText: loc?.cashReceived ?? 'Cash Received',

                      prefixText: 'Rs ',

                      isDense: true,

                      border: const OutlineInputBorder(),

                    ),

                    onChanged: (_) => setState(() {}),

                  ),

                ),

              ),

              const SizedBox(width: 6),

              // Quick tender buttons

              _quickCashButton(loc?.exactCash ?? 'Exact', grandTotal),

              const SizedBox(width: 4),

              _quickCashButton('500', 500),

              const SizedBox(width: 4),

              _quickCashButton('1000', 1000),

              const SizedBox(width: 4),

              _quickCashButton('5000', 5000),

            ],

          ),

          if (cashReceived > grandTotal) ...[

            const SizedBox(height: 6),

            Container(

              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),

              decoration: BoxDecoration(

                color: const Color(0xFFDCFCE7),

                borderRadius: BorderRadius.circular(6),

                border: Border.all(color: const Color(0xFF86EFAC)),

              ),

              child: Row(

                mainAxisAlignment: MainAxisAlignment.spaceBetween,

                children: [

                  Text(loc?.changeReturnToCustomer ?? 'Change Return to Customer:', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold, fontSize: 12)),

                  Text(

                    'Rs ${CurrencyFormatter.formatRaw(changeDue)}',

                    style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w900, fontSize: 15),

                  ),

                ],

              ),

            ),

          ],

          const SizedBox(height: 12),

          // Checkout Action Buttons

          Row(

            children: [

              _buildCheckoutButton(
                mode: _CheckoutPrintMode.none,
                backgroundColor: Colors.blueGrey.shade700,
                icon: Icons.check_circle_outline,
                label: loc?.saveSale ?? 'Save Sale',
              ),

              const SizedBox(width: 8),

              _buildCheckoutButton(
                mode: _CheckoutPrintMode.normal,
                backgroundColor: const Color(0xFF4F46E5),
                icon: Icons.receipt_long,
                label: 'Print Invoice',
              ),

              const SizedBox(width: 8),

              _buildCheckoutButton(
                mode: _CheckoutPrintMode.thermal,
                backgroundColor: const Color(0xFF0D9488),
                icon: Icons.print,
                label: loc?.printThermalReceipt ?? 'Print Receipt (Thermal)',
              ),

            ],

          ),

        ],

      ),

    );

  }

  Widget _buildCheckoutButton({
    required _CheckoutPrintMode mode,
    required Color backgroundColor,
    required IconData icon,
    required String label,
  }) {
    final isThisLoading = isSaving && _activePrintMode == mode;
    return Expanded(
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: mode == _CheckoutPrintMode.none ? null : 2,
        ),
        icon: isThisLoading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.grey.shade700,
                ),
              )
            : Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onPressed: isSaving ? null : () => _completeCheckout(printMode: mode),
      ),
    );
  }

  Widget _quickCashButton(String label, double amount) {

    return InkWell(

      onTap: () {

        setState(() {

          cashReceivedCtrl.text = amount.toStringAsFixed(0);

        });

      },

      child: Container(

        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),

        decoration: BoxDecoration(

          color: Colors.white,

          borderRadius: BorderRadius.circular(6),

          border: Border.all(color: const Color(0xFFD1D5DB)),

        ),

        child: Text(

          label,

          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),

        ),

      ),

    );

  }

}
