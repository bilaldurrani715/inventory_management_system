import 'dart:convert';
import 'package:inventory_management_system/presentation/widgets/dialogs/walkin_customer_dialog.dart';
import 'package:inventory_management_system/data/daos/sale_custom_fields_dao.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/models/transaction_charge.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_segmented_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/product_custom_fields_dao.dart';
import 'package:inventory_management_system/data/daos/product_materials_dao.dart';
import 'package:inventory_management_system/data/daos/investor_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

import 'package:inventory_management_system/data/daos/salesman_dao.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/screens/transaction_return_screen.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

/* ========================= TRANSACTION SCREEN ========================= */

class TransactionScreen extends StatefulWidget {
  const TransactionScreen({super.key});

  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  int currentBusinessId = 1;
  bool simpleSalesMode = false;
  bool isReturnTab = false;

  CashFlow flow = CashFlow.cashIn;
  PaymentType payment = PaymentType.cash;

  int? selectedPartyId;
  Map<String, String>? walkInCustomerDetails;
  double paidAmount = 0;
  DateTime paymentDate = DateTime.now();

  final billNoCtrl = TextEditingController();
  final vehicleNoCtrl = TextEditingController();
  final bankCtrl = TextEditingController();
  final accountCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  final transportCtrl = TextEditingController();
  final labourCtrl = TextEditingController();
  final discountCtrl = TextEditingController();

  List<Map<String, dynamic>> parties = [];
  double availableAdvance = 0.0;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> saleCustomFields = [];
  List<Map<String, dynamic>> globalInvestors = [];
  final List<_ItemRow> items = [_ItemRow()];

  String? selectedSalesman;
  List<String> salesmenList = [];

  List<Map<String, dynamic>> bankAccounts = [];
  int? selectedBankAccountId;

  bool isReservedSale = false;
  bool isDiscountPercent = false;
  bool transportBorneBySupplier = false;
  bool labourBorneBySupplier = false;
  bool _isSaving = false;
  bool? _savingPrintInvoice;

  @override
  void initState() {
    super.initState();
    _loadBaseData();
    CloudSyncService().syncFinishedTrigger.addListener(_loadBaseData);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadBaseData);
    billNoCtrl.dispose();
    vehicleNoCtrl.dispose();
    bankCtrl.dispose();
    accountCtrl.dispose();
    refCtrl.dispose();
    transportCtrl.dispose();
    labourCtrl.dispose();
    discountCtrl.dispose();
    super.dispose();
  }

  /* ========================= DATA ========================= */

  Future<void> _loadBaseData() async {
    currentBusinessId = await UserDao.getActiveBusinessId();
    final rawProducts = await ProductDao.getAll(businessId: currentBusinessId);

    final settings = await BusinessSettingsDao.getSettings(currentBusinessId);
    final showCustomDetails = (settings?['show_custom_details'] ?? 1) == 1;

    final features = await BusinessSettingsDao.getFeatures(currentBusinessId);
    final simpleModeFeature = features.firstWhere(
      (f) => f['feature_name'] == 'simple_sales_mode',
      orElse: () => {'enabled': 0},
    );
    simpleSalesMode = simpleModeFeature['enabled'] == 1;

    // Fetch custom values and build display name
    final List<Map<String, dynamic>> enrichedProducts = [];
    for (var p in rawProducts) {
      final customValues = await ProductCustomFieldsDao.getProductValues(
        p['id'],
      );
      String displayName = p['name'];
      if (showCustomDetails && customValues.isNotEmpty) {
        final customStr = customValues
            .map((e) => '${e['name']}: ${e['value']}')
            .join(', ');
        displayName = '$displayName ($customStr)';
      }
      enrichedProducts.add({...p, 'display_name': displayName});
    }
    products = enrichedProducts;

    globalInvestors = await InvestorDao.getAll(currentBusinessId);
    saleCustomFields = await SaleCustomFieldsDao.getFields(currentBusinessId);

    await _loadParties();

    if (InvoiceTemplateConfig.showSalesmanInInvoice) {
      final loadedSalesmen = await SalesmanDao.getAllSalesmenNames(
        currentBusinessId,
      );
      salesmenList = List<String>.from(loadedSalesmen);

      // Auto-assign logged-in user if they have the SALESMAN role
      final activeUser = await UserDao.getActiveUserRow();
      final userRole = activeUser?['role']?.toString();
      final userName = activeUser?['name']?.toString().trim();

      if (userRole == 'SALESMAN' && userName != null && userName.isNotEmpty) {
        if (!salesmenList.contains(userName)) {
          salesmenList.insert(0, userName);
        }
        selectedSalesman = userName;
      } else if (salesmenList.isNotEmpty &&
          (selectedSalesman == null ||
              !salesmenList.contains(selectedSalesman))) {
        selectedSalesman = salesmenList.first;
      }
    } else {
      salesmenList = [];
      selectedSalesman = null;
    }

    final rawBankAccounts = await BankAccountDao.getAllAccounts(
      currentBusinessId,
    );
    bankAccounts = rawBankAccounts;
    if (bankAccounts.isNotEmpty &&
        (selectedBankAccountId == null ||
            !bankAccounts.any((b) => b['id'] == selectedBankAccountId))) {
      selectedBankAccountId = bankAccounts.first['id'] as int;
      bankCtrl.text = bankAccounts.first['bank_name']?.toString() ?? '';
      accountCtrl.text = bankAccounts.first['account_number']?.toString() ?? '';
    }

    billNoCtrl.text = await TransactionDao.getNextSaleBillNo(currentBusinessId);

    if (!mounted) return;
    setState(() {});
  }

  Future<Map<String, dynamic>?> _searchDialog({
    required String label,
    required List<Map<String, dynamic>> items,
    String nameField = 'name',
  }) async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> filtered = List.from(items);

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            void filter(String value) {
              setDialog(() {
                filtered = items.where((e) {
                  final text = (e[nameField] ?? '').toString().toLowerCase();
                  final idStr = (e['id'] ?? '').toString().toLowerCase();
                  return text.contains(value.toLowerCase()) ||
                      idStr.contains(value.toLowerCase());
                }).toList();
              });
            }

            return AlertDialog(
              title: Text('${loc?.search ?? 'Search'} $label'),
              content: SizedBox(
                width: 420,
                height: 450,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                  hintText: loc?.typeToSearch ?? 'Type to search...',
                      ),
                      onChanged: filter,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final item = filtered[i];

                          return ListTile(
                            title: Text(item[nameField]),
                            subtitle:
                                label == 'Product' && item['stock'] != null
                                ? () {
                                    final stock = (item['stock'] as num)
                                        .toDouble();
                                    final formattedStock =
                                        StockFormatter.format(
                                          stock,
                                          item['unit'] ?? 'PCS',
                                          isSubUnitEnabled:
                                              item['is_sub_unit_enabled'] == 1,
                                          conversionRate:
                                              (item['conversion_rate'] as num?)
                                                  ?.toDouble() ??
                                              1.0,
                                          subUnit: item['sub_unit'] ?? '',
                                        );
                                    return Text(
                                      'Stock: $formattedStock',
                                      style: TextStyle(
                                        color: stock <= 0
                                            ? Colors.red
                                            : Colors.green,
                                        fontSize: 12,
                                      ),
                                    );
                                  }()
                                : null,
                            onTap: () {
                              Navigator.pop(context, item);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAddPartyDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final fatherNameCtrl = TextEditingController();
    final cnicCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final balanceCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          flow == CashFlow.cashIn
              ? (AppLocalizations.of(context)?.addCustomer ?? 'Add Customer')
              : (AppLocalizations.of(context)?.addSupplier ?? 'Add Supplier'),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: loc?.name ?? 'Name',
                  hintText:
                      (AppLocalizations.of(
                        context,
                      )?.enterCustomerSupplierName ??
                      'Enter customer / supplier name'),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.contacts),
                    tooltip: loc?.importFromContacts ?? 'Import from Contacts',
                    onPressed: () async {
                      final contact = await ContactHelper.pickContact();
                      if (contact != null) {
                        nameCtrl.text = contact['name'] ?? '';
                        if (contact['phone']?.isNotEmpty ?? false) {
                          phoneCtrl.text = contact['phone']!;
                        }
                      }
                    },
                  ),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return loc?.requiredField ?? 'Required';
                  }
                  return null; // async check happens on Save
                },
              ),

              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                decoration: InputDecoration(
                  labelText: loc?.phoneOptional ?? 'Phone (optional)',
                  hintText: loc?.phoneHint ?? 'e.g. 03000000000',
                ),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return null; // ✅ optional
                  }

                  final value = v.trim();

                  // digits with optional +
                  final phoneRegex = RegExp(r'^\+?\d{10,15}$');

                  if (!phoneRegex.hasMatch(value)) {
                    return loc?.enterValidPhoneNumber ??
                        'Enter a valid phone number';
                  }

                  return null;
                },
              ),
              if (flow == CashFlow.cashIn) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: fatherNameCtrl,
                  decoration: InputDecoration(
                    labelText: loc?.fatherNameOptional ?? "Father's Name (optional)",
                    hintText: loc?.nameExampleHint ?? 'e.g. Abdul Rehman',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cnicCtrl,
                  decoration: InputDecoration(
                    labelText: loc?.cnicOptional ?? 'CNIC / National ID (optional)',
                    hintText: loc?.cnicExampleHint ?? 'e.g. 35202-1234567-1',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: addressCtrl,
                decoration: InputDecoration(
                  labelText: loc?.addressOptional ?? 'Address (optional)',
                  hintText:
                      (AppLocalizations.of(
                        context,
                      )?.enterBusinessShippingAddress ??
                      'Enter business or shipping address'),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: balanceCtrl,
                decoration: InputDecoration(
                  labelText: loc?.previousBalanceOptional ??
                      'Previous Balance (optional)',
                  hintText:
                      loc?.enterOpeningBalanceIfAny ??
                      'Enter opening balance if any',
                ),
                keyboardType: TextInputType.number,
              ),
            ],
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

              final name = nameCtrl.text.trim();
              final type = flow == CashFlow.cashIn ? 'customer' : 'supplier';

              final exists = await PartyDao.partyExists(
                businessId: currentBusinessId,
                name: name,
                type: type,
              );

              if (exists) {
                _msg('$type already exists');
                return;
              }

              final newPartyId = await PartyDao.insertParty(
                businessId: currentBusinessId,
                name: name,
                phone: phoneCtrl.text.trim().isEmpty
                    ? null
                    : phoneCtrl.text.trim(),
                address: addressCtrl.text.trim().isEmpty
                    ? null
                    : addressCtrl.text.trim(),
                fatherName: fatherNameCtrl.text.trim().isEmpty
                    ? null
                    : fatherNameCtrl.text.trim(),
                cnic: cnicCtrl.text.trim().isEmpty
                    ? null
                    : cnicCtrl.text.trim(),
                type: type,
                previousBalance: double.tryParse(balanceCtrl.text.trim()),
              );

              await _loadParties();
              setState(() {
                selectedPartyId = newPartyId;
              });

              if (mounted) Navigator.pop(context);
            },
          ),
        ],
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
    final List<Map<String, dynamic>> materialsList = [];

    final fields = await ProductCustomFieldsDao.getFields(currentBusinessId);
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
                        items: [
                          const DropdownMenuItem(value: 'KG', child: Text('KG')),
                          DropdownMenuItem(value: 'PCS', child: Text(loc?.piece ?? 'Piece')),
                          DropdownMenuItem(value: 'FT', child: Text(loc?.feet ?? 'Feet')),
                          DropdownMenuItem(value: 'M', child: Text(loc?.meter ?? 'Meter')),
                          DropdownMenuItem(value: 'TON', child: Text(loc?.ton ?? 'Ton')),
                          DropdownMenuItem(value: 'SET', child: Text(loc?.set ?? 'Set')),
                          DropdownMenuItem(value: 'CTN', child: Text(loc?.carton ?? 'Carton')),
                          DropdownMenuItem(
                            value: 'DOZ',
                            child: Text(loc?.dozen12 ?? 'Dozzen(12)'),
                          ),
                          DropdownMenuItem(value: 'Box', child: Text(loc?.boxUnit ?? 'Box')),
                          DropdownMenuItem(value: 'Pack', child: Text(loc?.packUnit ?? 'Pack')),
                          DropdownMenuItem(value: 'Gram', child: Text(loc?.gramUnit ?? 'Gram')),
                          DropdownMenuItem(
                            value: 'Bottle',
                            child: Text(loc?.bottleUnit ?? 'Bottle'),
                          ),
                          const DropdownMenuItem(value: 'ML', child: Text('ML')),
                          DropdownMenuItem(
                            value: 'Liter',
                            child: Text(loc?.literUnit ?? 'Liter'),
                          ),
                          DropdownMenuItem(value: 'Inch', child: Text(loc?.inchUnit ?? 'Inch')),
                          DropdownMenuItem(value: 'NONE', child: Text(loc?.noneOption ?? 'NONE')),
                        ],
                        onChanged: (v) => setStateDialog(() => unit = v!),
                      ),
                    ],

                    const SizedBox(height: 12),
                    TextFormField(
                      controller: buyPriceCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.buyPrice ?? 'Buy / Cost Price',
                        prefixText: 'PKR ',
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
                        prefixText: 'PKR ',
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
                      title: Text(
                        loc?.selfManufactured ?? 'Self-Manufactured (In-House)',
                      ),
                      subtitle: Text(
                        loc?.selfManufacturedDesc ??
                            'Enable to define raw materials & in-house production',
                      ),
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
                          labelText:
                              '${loc?.openingStockInitialQty ?? 'Opening Stock / Initial Qty'} ($unit)',
                          hintText:
                              loc?.initialManufacturedQtyInStock ??
                              'Initial manufactured qty in stock',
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
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.precision_manufacturing,
                                      size: 18,
                                      color: Color(0xFF15803D),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      loc?.rawMaterialsRecipe ??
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
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    setStateDialog(() {
                                      materialsList.add({
                                        'material_product_id': null,
                                        'ctrl': TextEditingController(
                                          text: '1',
                                        ),
                                      });
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.add,
                                    size: 16,
                                    color: Color(0xFF15803D),
                                  ),
                                  label: Text(
                                    loc?.addMaterial ?? 'Add Material',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (materialsList.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  loc?.noRawMaterialsConfigured ??
                                      'No raw materials configured. Click "+ Add Material" to select consumed products.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF4B5563),
                                  ),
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
                                        decoration: InputDecoration(
                  labelText: loc?.rawMaterial ??
                                              'Raw Material',
                                          isDense: true,
                                          border: OutlineInputBorder(),
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 10,
                                          ),
                                        ),
                                        items: products.map((prod) {
                                          return DropdownMenuItem<int>(
                                            value: prod['id'] as int,
                                            child: Text(
                                              '${prod['name']} (${prod['unit']})',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          );
                                        }).toList(),
                                        onChanged: (v) {
                                          setStateDialog(() {
                                            m['material_product_id'] = v;
                                          });
                                        },
                                        validator: (v) =>
                                            v == null ? 'Select' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller:
                                            m['ctrl'] as TextEditingController,
                                        decoration: InputDecoration(
                                          labelText:
                                              '${loc?.quantity ?? 'Qty'} / 1 $unit',
                                          isDense: true,
                                          border: const OutlineInputBorder(),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 10,
                                              ),
                                        ),
                                        keyboardType: TextInputType.number,
                                        style: const TextStyle(fontSize: 12.5),
                                        validator: (v) {
                                          final val = double.tryParse(v ?? '');
                                          if (val == null || val <= 0)
                                            return 'Invalid';
                                          return null;
                                        },
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                        size: 20,
                                      ),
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
                      title: Text(
                        loc?.enableSubUnitDesc ??
                            'Enable Sub-Unit (e.g. Retail Box/Bottle)',
                      ),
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
                              value:
                                  [
                                    'KG',
                                    'PCS',
                                    'FT',
                                    'M',
                                    'TON',
                                    'SET',
                                    'CTN',
                                    'DOZ',
                                    'Box',
                                    'Pack',
                                    'Gram',
                                    'Bottle',
                                    'ML',
                                    'Liter',
                                    'Inch',
                                  ].contains(subUnitCtrl.text)
                                  ? subUnitCtrl.text
                                  : 'Bottle',
                              decoration: InputDecoration(
                  labelText: loc?.subUnit ?? 'Sub Unit',
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: 'KG',
                                  child: Text('KG'),
                                ),
                                DropdownMenuItem(
                                  value: 'PCS',
                                  child: Text(loc?.piece ?? 'Piece'),
                                ),
                                DropdownMenuItem(
                                  value: 'FT',
                                  child: Text(loc?.feet ?? 'Feet'),
                                ),
                                DropdownMenuItem(
                                  value: 'M',
                                  child: Text(loc?.meter ?? 'Meter'),
                                ),
                                DropdownMenuItem(
                                  value: 'TON',
                                  child: Text(loc?.ton ?? 'Ton'),
                                ),
                                DropdownMenuItem(
                                  value: 'SET',
                                  child: Text(loc?.set ?? 'Set'),
                                ),
                                DropdownMenuItem(
                                  value: 'CTN',
                                  child: Text(loc?.carton ?? 'Carton'),
                                ),
                                DropdownMenuItem(
                                  value: 'DOZ',
                                  child: Text(loc?.dozen12 ?? 'Dozzen(12)'),
                                ),
                                DropdownMenuItem(
                                  value: 'Box',
                                  child: Text(loc?.boxUnit ?? 'Box'),
                                ),
                                DropdownMenuItem(
                                  value: 'Pack',
                                  child: Text(loc?.packUnit ?? 'Pack'),
                                ),
                                DropdownMenuItem(
                                  value: 'Gram',
                                  child: Text(loc?.gramUnit ?? 'Gram'),
                                ),
                                DropdownMenuItem(
                                  value: 'Bottle',
                                  child: Text(loc?.bottleUnit ?? 'Bottle'),
                                ),
                                const DropdownMenuItem(
                                  value: 'ML',
                                  child: Text('ML'),
                                ),
                                DropdownMenuItem(
                                  value: 'Liter',
                                  child: Text(loc?.literUnit ?? 'Liter'),
                                ),
                                DropdownMenuItem(
                                  value: 'Inch',
                                  child: Text(loc?.inchUnit ?? 'Inch'),
                                ),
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
                              decoration: InputDecoration(
                  labelText: loc?.conversionRate ?? 'Conversion Rate',
                                hintText:
                                    loc?.howManyInOneBaseUnit ??
                                    'How many in 1 Base Unit?',
                                border: const OutlineInputBorder(),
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
                        'If enabled, inventory can be sold in \'$unit\' or \'${subUnitCtrl.text}\'. 1 $unit = ${convRateCtrl.text} ${subUnitCtrl.text}.',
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
                    businessId: currentBusinessId,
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

                  // Save raw materials / BOM recipe if self-manufactured
                  if (isManufactured && materialsList.isNotEmpty) {
                    await ProductMaterialsDao.saveMaterials(
                      businessId: currentBusinessId,
                      parentProductId: productId,
                      materials: materialsList.map((m) {
                        return {
                          'material_product_id': m['material_product_id'],
                          'quantity_per_unit':
                              double.tryParse(
                                (m['ctrl'] as TextEditingController).text
                                    .trim(),
                              ) ??
                              1.0,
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

                  await _loadBaseData();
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

  Future<void> _loadParties() async {
    final type = flow == CashFlow.cashIn ? 'customer' : 'supplier';
    parties = await PartyDao.getByType(
      businessId: currentBusinessId,
      type: type,
    );
    if (selectedPartyId != null &&
        !parties.any((p) => p['id'] == selectedPartyId)) {
      selectedPartyId = null;
      availableAdvance = 0.0;
    } else if (selectedPartyId != null) {
      _loadPartyAdvance(selectedPartyId);
    }
  }

  Future<void> _loadPartyAdvance(int? partyId) async {
    if (partyId == null) {
      if (mounted) setState(() => availableAdvance = 0.0);
      return;
    }
    final adv = await PartyDao.getAvailableAdvance(
      partyId,
      flow == CashFlow.cashIn,
    );
    if (mounted) {
      setState(() => availableAdvance = adv);
    }
  }

  /* ========================= ITEMS ========================= */

  void _addItem() => setState(() => items.add(_ItemRow()));

  void _removeItem(_ItemRow row) {
    if (items.length == 1) return;
    row.dispose();
    setState(() => items.remove(row));
  }

  double get totalAmount => items.fold(0, (s, i) => s + i.total);

  double get chargesTotal {
    final transport = double.tryParse(transportCtrl.text) ?? 0;
    final labour = double.tryParse(labourCtrl.text) ?? 0;

    return transport + labour;
  }

  double get supplierAdjustedCharges {
    if (flow != CashFlow.cashOut) return 0.0;
    double adj = 0.0;
    if (transportBorneBySupplier) {
      adj += double.tryParse(transportCtrl.text) ?? 0;
    }
    if (labourBorneBySupplier) {
      adj += double.tryParse(labourCtrl.text) ?? 0;
    }
    return adj;
  }

  double get calculatedDiscount {
    if (!InvoiceTemplateConfig.showProductDiscount) return 0.0;
    final d = double.tryParse(discountCtrl.text) ?? 0;
    if (d <= 0) return 0;
    if (isDiscountPercent) {
      return (totalAmount * d) / 100;
    }
    return d;
  }

  double get grandTotal =>
      totalAmount - calculatedDiscount + (flow == CashFlow.cashIn ? chargesTotal : 0.0);

  double get advanceToAdjust {
    if (availableAdvance <= 0.0001) return 0.0;
    final billPending = (grandTotal - paidAmount - supplierAdjustedCharges)
        .clamp(0.0, double.infinity);
    return availableAdvance >= billPending ? billPending : availableAdvance;
  }

  double get remaining {
    final net =
        grandTotal - paidAmount - supplierAdjustedCharges - advanceToAdjust;
    return net > 0 ? net : 0.0;
  }

  double get overAmount {
    final net = paidAmount - (grandTotal - supplierAdjustedCharges);
    return net > 0 ? net : 0.0;
  }

  /* ========================= SAVE ========================= */

  Future<void> _handleSavePressed({required bool printInvoice}) async {
    setState(() {
      _isSaving = true;
      _savingPrintInvoice = printInvoice;
    });
    try {
      await _saveTransaction(printInvoice: printInvoice);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _savingPrintInvoice = null;
        });
      }
    }
  }

  Future<void> _saveTransaction({bool printInvoice = false}) async {
    final charges = <TransactionCharge>[];
    try {
      if (selectedPartyId == null && flow == CashFlow.cashIn) {
        _msg(
          (AppLocalizations.of(context)?.selectCustomerOrSupplier ??
              'Select customer'),
        );
        return;
      }

      final enteredBillNo = billNoCtrl.text.trim();
      if (enteredBillNo.isEmpty) {
        _msg(
          flow == CashFlow.cashIn
              ? (AppLocalizations.of(context)?.billNumberRequired ??
                    'Bill number is required')
              : (AppLocalizations.of(context)?.batchNumberRequired ??
                    'Batch number is required'),
        );
        return;
      }

      final txType = flow == CashFlow.cashIn ? 'sale' : 'purchase';
      final duplicateExists = await TransactionDao.billExists(
        businessId: currentBusinessId,
        billNo: enteredBillNo,
        type: txType,
      );
      if (duplicateExists) {
        if (flow == CashFlow.cashOut) {
          final nextSuggested = await TransactionDao.getNextPurchaseBillNo(
            currentBusinessId,
          );
          _msg(
            'Batch #$enteredBillNo already exists! Batch number must be unique. Suggested: Batch #$nextSuggested',
          );
          billNoCtrl.text = nextSuggested;
        } else {
          final nextSuggested = await TransactionDao.getNextSaleBillNo(
            currentBusinessId,
          );
          _msg(
            'Bill #$enteredBillNo already exists! Auto-updated to next available Bill #$nextSuggested',
          );
          billNoCtrl.text = nextSuggested;
        }
        setState(() {});
        return;
      }

      // Check stock_batches uniqueness for purchases
      if (flow == CashFlow.cashOut) {
        final stockBatchDuplicate = await StockBatchDao.batchExists(
          enteredBillNo,
          businessId: currentBusinessId,
        );
        if (stockBatchDuplicate) {
          final nextSuggested = await TransactionDao.getNextPurchaseBillNo(
            currentBusinessId,
          );
          _msg(
            'Batch #$enteredBillNo already exists in stock! Batch number must be unique. Suggested: Batch #$nextSuggested',
          );
          billNoCtrl.text = nextSuggested;
          setState(() {});
          return;
        }
      }

      if (items.isEmpty) {
        _msg(
          (AppLocalizations.of(context)?.addAtLeastOneProduct ??
              'Add at least one product'),
        );
        return;
      }

      final inputs = <TransactionItemInput>[];

      charges.clear();
      final transport = double.tryParse(transportCtrl.text);
      if (transport != null && transport > 0) {
        charges.add(
          TransactionCharge(
            type: 'transport',
            amount: transport,
            borneBy: flow == CashFlow.cashIn
                ? 'customer'
                : (transportBorneBySupplier ? 'supplier' : 'company'),
          ),
        );
      }

      final labour = double.tryParse(labourCtrl.text);
      if (labour != null && labour > 0) {
        charges.add(
          TransactionCharge(
            type: 'labour',
            amount: labour,
            borneBy: flow == CashFlow.cashIn
                ? 'customer'
                : (labourBorneBySupplier ? 'supplier' : 'company'),
          ),
        );
      }

      for (final i in items) {
        if (i.productId == null || i.saleQty <= 0 || i.price <= 0) {
          _msg(
            (AppLocalizations.of(context)?.invalidProductQtyOrPrice ??
                'Invalid product, quantity, or price'),
          );
          return;
        }

        if (!simpleSalesMode &&
            flow == CashFlow.cashIn &&
            i.batchId == null &&
            i.batches.isNotEmpty &&
            !isReservedSale) {
          _msg(
            (AppLocalizations.of(context)?.selectBatchForAllProducts ??
                'Select batch for all products'),
          );
          return;
        }

        // 🛑 PREVENT OVERSELLING: Validate stock limits before proceeding
        if (flow == CashFlow.cashIn && !isReservedSale) {
          double calcBaseQty = i.baseQty;
          if (i.useConversion) {
            if (i.isIronMode || i.isTRMode) {
              calcBaseQty = i.saleQty;
            } else {
              calcBaseQty = i.conversionMultiply
                  ? i.saleQty * i.conversionFactor
                  : i.saleQty / i.conversionFactor;
            }
          }

          if (i.batchId != null) {
            // Option 1: Manual Batch Selection -> Check selected batch remaining
            final batch = i.batches.firstWhere(
              (b) => b['id'] == i.batchId,
              orElse: () => <String, dynamic>{},
            );
            final remaining =
                (batch['remaining_qty'] as num?)?.toDouble() ?? 0.0;
            if (calcBaseQty > remaining) {
              final cNo = batch['container_no'] ?? 'Selected Batch';
              _msg(
                '❌ Cannot Sell: Batch #$cNo only has $remaining available in stock. You entered $calcBaseQty.',
              );
              return;
            }
          } else {
            // Option 2: FIFO Auto-deduct Mode -> Check total available product stock
            final prod = products.firstWhere(
              (p) => p['id'] == i.productId,
              orElse: () => <String, dynamic>{},
            );
            final totalStock = (prod['stock'] as num?)?.toDouble() ?? 0.0;
            if (calcBaseQty > totalStock) {
              final pName = prod['display_name'] ?? prod['name'] ?? 'Product';
              _msg(
                '❌ Cannot Sell: "$pName" only has $totalStock available in total stock across all batches. You entered $calcBaseQty.',
              );
              return;
            }
          }
        }

        double dbQty = i.saleQty;
        double dbBaseQty = i.baseQty;
        double dbPrice = i.price;
        String sUnit = i.saleUnit.isEmpty ? i.baseUnit : i.saleUnit;
        String bUnit = i.baseUnit;

        if (i.useConversion) {
          if (i.isIronMode) {
            final weightPerPiece = i.garderLength * i.garderRate;
            if (weightPerPiece > 0) {
              dbQty = i.saleQty * weightPerPiece;
              dbBaseQty = i.saleQty;
              dbPrice = i.price / weightPerPiece;
              sUnit = 'KG';
              bUnit = 'PCS';
            }
          } else if (i.isTRMode) {
            dbQty = i.saleQty;
            dbBaseQty = i.saleQty;
            dbPrice = i.price;
            sUnit = 'KG';
            bUnit = 'KG';
          } else {
            dbBaseQty = i.conversionMultiply
                ? i.saleQty * i.conversionFactor
                : i.saleQty / i.conversionFactor;
          }
        }

        String? customAttributesJson;
        String? resolvedSerial;

        if (i.customFieldValues.isNotEmpty) {
          customAttributesJson = jsonEncode(i.customFieldValues);
          resolvedSerial = i.customFieldValues.entries
              .map((e) => "${e.key}: ${e.value}")
              .join(' | ');
        }

        double? finalCustomCost;
        if (i.useCustomCostRate) {
          final double? enteredCost = double.tryParse(i.costRateController.text.trim()) ?? i.customCostRate;
          if (enteredCost != null && enteredCost > 0) {
            finalCustomCost = enteredCost;
          }
        }

        inputs.add(
          TransactionItemInput(
            productId: i.productId!,
            saleQty: dbQty,
            baseQty: dbBaseQty,
            saleUnit: sUnit,
            baseUnit: bUnit,
            price: dbPrice,
            customCostRate: finalCustomCost,
            unitLength: (i.isIronMode || i.isTRMode) ? i.garderLength : 1.0,
            weightPerUnit: (i.isIronMode || i.isTRMode) ? i.garderRate : 1.0,
            batchId: i.batchId,
            investorId: i.investorId,
            serialNo: resolvedSerial,
            customAttributes: customAttributesJson,
          ),
        );
      }

      final txId = await TransactionService.createTransaction(
        businessId: currentBusinessId,
        charges: charges,
        flow: flow,
        paymentType: payment,
        bankAccountId: payment == PaymentType.credit
            ? selectedBankAccountId
            : null,
        partyId: selectedPartyId!,
        billNo: billNoCtrl.text.trim(),
        salesman: flow == CashFlow.cashIn ? selectedSalesman : null,
        vehicleNo:
            flow == CashFlow.cashOut && vehicleNoCtrl.text.trim().isNotEmpty
            ? vehicleNoCtrl.text.trim()
            : null,
        items: inputs,
        paidAmount: paidAmount,
        paymentDate: paymentDate,
        isReservedSale: isReservedSale,
        discount: calculatedDiscount,
        discountPercent: isDiscountPercent
            ? (double.tryParse(discountCtrl.text) ?? 0.0)
            : 0.0,
        customerDetails:
            walkInCustomerDetails != null && walkInCustomerDetails!.isNotEmpty
            ? jsonEncode(walkInCustomerDetails)
            : null,
        bank: payment == PaymentType.credit && bankCtrl.text.trim().isNotEmpty
            ? bankCtrl.text.trim()
            : null,
        account:
            payment == PaymentType.credit && accountCtrl.text.trim().isNotEmpty
            ? accountCtrl.text.trim()
            : null,
        ref: payment == PaymentType.credit && refCtrl.text.trim().isNotEmpty
            ? refCtrl.text.trim()
            : null,
      );

      if (printInvoice && mounted) {
        try {
          final txDetails = await TransactionDao.getTransactionWithItems(txId);
          final dbParty = await PartyDao.getById(selectedPartyId!);
          final printParty = Map<String, dynamic>.from(
            dbParty ?? {'id': selectedPartyId},
          );
          final itemsList = List<Map<String, dynamic>>.from(
            txDetails['items'] ?? [],
          );
          await PdfService.generateInvoicePdf(
            party: printParty,
            invoice: txDetails,
            items: itemsList,
            share: false,
            context: context,
          );
        } catch (printErr) {
          AppLogger.e('Invoice print error: $printErr', printErr);
          if (mounted) {
            _msg('Saved, but failed to print invoice: $printErr');
          }
        }
      }

      if (!mounted) return;

      _msg(
        isReservedSale
            ? (AppLocalizations.of(context)?.saleReservedSuccessfully ??
                  'Sale reserved successfully')
            : (AppLocalizations.of(context)?.transactionSavedSuccessfully ??
                  'Transaction saved successfully'),
      );

      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } catch (e) {
      AppLogger.e('Error generating invoice: $e', e);
      _msg(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _msg(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    final remaining = grandTotal - paidAmount;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showSidebar = constraints.maxWidth >= kTabletWidth;

          return Scaffold(
            appBar: showSidebar
                ? null
                : AppBar(
                    title: Text(
                      (AppLocalizations.of(context)?.newTransaction ??
                          'New Transaction'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    centerTitle: true,
                    elevation: 0,
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                  ),
            drawer: showSidebar
                ? null
                : const Sidebar(activeRoute: AppRoutes.transaction),
            bottomNavigationBar: showSidebar
                ? null
                : BottomNavigationBar(
                    currentIndex: 3,
                    type: BottomNavigationBarType.fixed,
                    selectedItemColor: AppColors.primary,
                    unselectedItemColor: Colors.grey,
                    onTap: (idx) {
                      if (idx == 0)
                        Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.dashboard,
                        );
                      if (idx == 1)
                        Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.products,
                        );
                      if (idx == 2)
                        Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.expenses,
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
                if (showSidebar)
                  const Sidebar(activeRoute: AppRoutes.transaction),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          isReturnTab
                              ? 'Product Returns'
                              : (flow == CashFlow.cashIn
                                    ? (AppLocalizations.of(context)?.newSale ??
                                          'New Sale')
                                    : (AppLocalizations.of(
                                            context,
                                          )?.newPurchase ??
                                          'New Purchase')),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _flowSelector(),
                        const SizedBox(height: 16),
                        if (isReturnTab)
                          const Expanded(child: TransactionReturnTab())
                        else
                          Expanded(
                            child: ListView(
                              children: [
                                /// 📅 TRANSACTION DATE PICKER (MOVING TO TOP)
                                InkWell(
                                  onTap: () async {
                                    final d = await showDatePicker(
                                      context: context,
                                      initialDate: paymentDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime.now(),
                                    );
                                    if (d != null)
                                      setState(() => paymentDate = d);
                                  },
                                  child: InputDecorator(
                                    decoration: InputDecoration(
                                      labelText:
                                          (AppLocalizations.of(
                                            context,
                                          )?.transactionDate ??
                                          'Transaction Date'),
                                      prefixIcon: const Icon(
                                        Icons.calendar_today,
                                      ),
                                    ),
                                    child: Text(
                                      paymentDate
                                          .toIso8601String()
                                          .split('T')
                                          .first,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                _partySelector(),
                                const SizedBox(height: 16),
                                if (flow == CashFlow.cashIn &&
                                    InvoiceTemplateConfig.showReserveStock)
                                  SwitchListTile(
                                    title: Text(
                                      (AppLocalizations.of(
                                            context,
                                          )?.reserveProduct ??
                                          'Reserve product (deliver later)'),
                                    ),
                                    subtitle: Text(
                                      (AppLocalizations.of(
                                            context,
                                          )?.reserveProductDesc ??
                                          'Products will be recorded as reserved. Stock won\'t be locked or deducted until you release it later.'),
                                    ),
                                    value: isReservedSale,
                                    onChanged: (v) =>
                                        setState(() => isReservedSale = v),
                                  ),

                                const SizedBox(height: 16),
                                if (flow == CashFlow.cashOut)
                                  LayoutBuilder(
                                    builder: (context, c) {
                                      if (c.maxWidth < 450) {
                                        return Column(
                                          children: [
                                            AppTextField(
                                              controller: billNoCtrl,
                                              label:
                                                  '${AppLocalizations.of(context)?.batchNumber ?? 'Batch Number'} *',
                                              prefixIcon: const Icon(
                                                Icons.qr_code,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            AppTextField(
                                              controller: vehicleNoCtrl,
                                              label: 'Vehicle No. (Optional)',
                                              hintText:
                                                  'e.g. LEA-1234 / Truck 5',
                                              prefixIcon: const Icon(
                                                Icons.local_shipping_outlined,
                                                size: 20,
                                              ),
                                            ),
                                          ],
                                        );
                                      }
                                      return Row(
                                        children: [
                                          Expanded(
                                            child: AppTextField(
                                              controller: billNoCtrl,
                                              label:
                                                  '${AppLocalizations.of(context)?.batchNumber ?? 'Batch Number'} *',
                                              prefixIcon: const Icon(
                                                Icons.qr_code,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: AppTextField(
                                              controller: vehicleNoCtrl,
                                              label: 'Vehicle No. (Optional)',
                                              hintText:
                                                  'e.g. LEA-1234 / Truck 5',
                                              prefixIcon: const Icon(
                                                Icons.local_shipping_outlined,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  )
                                else
                                  AppTextField(
                                    controller: billNoCtrl,
                                    label: flow == CashFlow.cashIn
                                        ? (AppLocalizations.of(
                                                context,
                                              )?.billNumber ??
                                              'Bill Number')
                                        : (AppLocalizations.of(
                                                context,
                                              )?.batchNumber ??
                                              'Batch Number'),
                                    prefixIcon: const Icon(
                                      Icons.receipt_long,
                                      size: 20,
                                    ),
                                  ),
                                if (flow == CashFlow.cashIn &&
                                    InvoiceTemplateConfig
                                        .showSalesmanInInvoice &&
                                    salesmenList.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  DropdownButtonFormField<String>(
                                    value:
                                        salesmenList.contains(selectedSalesman)
                                        ? selectedSalesman
                                        : null,
                                    decoration: InputDecoration(
                                      labelText:
                                          AppLocalizations.of(
                                            context,
                                          )?.salesman ??
                                          'Salesman',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 14,
                                          ),
                                    ),
                                    items: [
                                      DropdownMenuItem<String>(
                                        value: null,
                                        child: Text(loc?.none ?? 'None'),
                                      ),
                                      ...salesmenList.map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(s),
                                        ),
                                      ),
                                    ],
                                    onChanged: (val) =>
                                        setState(() => selectedSalesman = val),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                _itemsSection(),
                                const SizedBox(height: 16),
                                if (InvoiceTemplateConfig.showProductDiscount)
                                  _discountSection(),
                                if (InvoiceTemplateConfig.showProductDiscount)
                                  const SizedBox(height: 16),
                                _paidAmountField(),
                                const SizedBox(height: 16),
                                _paymentSection(),
                                _paymentDetailsSection(),
                                const SizedBox(height: 20),
                                Text(
                                  'Products Total: Rs ${totalAmount.toStringAsFixed(2)}',
                                ),

                                if (chargesTotal > 0)
                                  Text(
                                    'Charges: Rs ${chargesTotal.toStringAsFixed(2)}',
                                  ),
                                if (supplierAdjustedCharges > 0)
                                  Text(
                                    'Supplier Charge Deduction: -Rs ${supplierAdjustedCharges.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Color(0xFF1D4ED8),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (InvoiceTemplateConfig.showProductDiscount &&
                                    calculatedDiscount > 0)
                                  Text(
                                    'Discount: -Rs ${calculatedDiscount.toStringAsFixed(2)}${isDiscountPercent ? " (${discountCtrl.text.trim()}%)" : ""}',
                                    style: const TextStyle(
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                Text(
                                  '${loc?.grandTotal ?? 'Grand Total'}: Rs ${grandTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                if (advanceToAdjust > 0)
                                  Text(
                                    '${loc?.adjustedFromAdvance ?? 'Adjusted from Advance'}: -Rs ${advanceToAdjust.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (overAmount > 0)
                                  Text(
                                    '${loc?.overAmountAdvance ?? 'Over Amount (Advance for next bills)'}: Rs ${overAmount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Text(
                                  '${loc?.remaining ?? 'Remaining'}: Rs ${remaining.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    color: remaining > 0
                                        ? Colors.red
                                        : Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Wrap(
                                    alignment: WrapAlignment.end,
                                    spacing: 12,
                                    runSpacing: 8,
                                    children: [
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF4F46E5),
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: _isSaving
                                            ? null
                                            : () => _handleSavePressed(
                                                  printInvoice: true,
                                                ),
                                        icon: (_isSaving && _savingPrintInvoice == true)
                                            ? SizedBox(
                                                height: 18,
                                                width: 18,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.grey.shade700,
                                                ),
                                              )
                                            : const Icon(Icons.print, size: 18),
                                        label: const Text('Save & Print Invoice'),
                                      ),
                                      ElevatedButton(
                                        onPressed: _isSaving
                                            ? null
                                            : () => _handleSavePressed(
                                                  printInvoice: false,
                                                ),
                                        child: (_isSaving && _savingPrintInvoice == false)
                                            ? SizedBox(
                                                height: 18,
                                                width: 18,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.grey.shade700,
                                                ),
                                              )
                                            : Text(
                                                (AppLocalizations.of(
                                                      context,
                                                    )?.saveTransaction ??
                                                    'Save Transaction'),
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(height: 20),
                              ], // closes inner ListView children
                            ), // closes inner ListView
                          ), // closes Expanded
                      ], // closes Column children
                    ), // closes Column
                  ), // closes Padding
                ), // closes outer Expanded
              ], // closes Row children
            ), // closes Row
          ); // closes Scaffold
        }, // closes builder
      ),
    ); // closes PopScope
  }

  /* ========================= WIDGETS ========================= */

  Widget _flowSelector() {
    return AppSegmentedButton<String>(
      selected: {
        isReturnTab
            ? 'returns'
            : (flow == CashFlow.cashIn ? 'sale' : 'purchase'),
      },
      segments: [
        ButtonSegment(
          value: 'sale',
          label: Text((AppLocalizations.of(context)?.sale ?? 'Sale')),
          icon: const Icon(Icons.arrow_downward),
        ),
        ButtonSegment(
          value: 'purchase',
          label: Text((AppLocalizations.of(context)?.purchase ?? 'Purchase')),
          icon: const Icon(Icons.arrow_upward),
        ),
        ButtonSegment(
          value: 'returns',
          label: Text(loc?.returns ?? 'Returns'),
          icon: const Icon(Icons.assignment_return),
        ),
      ],
      onSelectionChanged: (value) async {
        if (value == 'returns') {
          isReturnTab = true;
        } else {
          isReturnTab = false;
          flow = (value == 'sale') ? CashFlow.cashIn : CashFlow.cashOut;
          await _loadParties();

          if (flow == CashFlow.cashIn) {
            billNoCtrl.text = await TransactionDao.getNextSaleBillNo(
              currentBusinessId,
            );
          } else {
            billNoCtrl.text = await TransactionDao.getNextPurchaseBillNo(
              currentBusinessId,
            );
          }
        }

        setState(() {});
      },
    );
  }

  Widget _partySelector() {
    final selectedName = parties
        .firstWhere((e) => e['id'] == selectedPartyId, orElse: () => {})
        .putIfAbsent('name', () => '');
    final isWalkInParty = selectedName.toLowerCase().contains('walk-in');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () async {
                  final result = await _searchDialog(
                    label: flow == CashFlow.cashIn
                        ? (AppLocalizations.of(context)?.customer ?? 'Customer')
                        : (AppLocalizations.of(context)?.supplier ??
                              'Supplier'),
                    items: parties,
                  );

                  if (result != null) {
                    setState(() {
                      selectedPartyId = result['id'];
                      final name = result['name']?.toString().trim() ?? '';
                      final isGeneric = name.toLowerCase().contains('walk-in');
                      if (isGeneric) {
                        walkInCustomerDetails = null;
                      } else {
                        // Auto-fill party details. If any detail is not saved, leave it empty.
                        walkInCustomerDetails = {
                          'name': name,
                          'father_name':
                              result['father_name']?.toString().trim() ?? '',
                          'cnic': result['cnic']?.toString().trim() ?? '',
                          'phone': result['phone']?.toString().trim() ?? '',
                          'address': result['address']?.toString().trim() ?? '',
                        };
                      }
                    });
                    _loadPartyAdvance(result['id']);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: flow == CashFlow.cashIn
                        ? (AppLocalizations.of(context)?.customer ?? 'Customer')
                        : (AppLocalizations.of(context)?.supplier ??
                              'Supplier (Optional for Self-Manufactured)'),
                  ),
                  child: Text(
                    selectedPartyId == null
                        ? 'Select ${flow == CashFlow.cashIn ? (AppLocalizations.of(context)?.customer ?? 'Customer') : (AppLocalizations.of(context)?.supplier ?? 'Supplier')}'
                        : (isWalkInParty &&
                                  walkInCustomerDetails != null &&
                                  walkInCustomerDetails!['name']?.isNotEmpty ==
                                      true
                              ? '${walkInCustomerDetails!['name']} (Walk-in)'
                              : selectedName),
                    style: TextStyle(
                      color: selectedPartyId == null
                          ? Colors.grey
                          : Theme.of(context).textTheme.bodyMedium!.color,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: _showAddPartyDialog,
            ),
          ],
        ),
        if (walkInCustomerDetails != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDFA),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF99F6E4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          size: 16,
                          color: Color(0xFF0D9488),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isWalkInParty
                              ? (flow == CashFlow.cashIn
                                    ? (loc?.walkInCustomerDetailsInvoiceOnly ??
                                          'Walk-in Customer Details (Invoice Only)')
                                    : (loc?.walkInSellerDetailsPurchaseSlipOnly ??
                                          'Walk-in Seller Details (Purchase Slip Only)'))
                              : (flow == CashFlow.cashIn
                                    ? (loc?.customerInfoForInvoice ??
                                          'Customer Info (For Invoice)')
                                    : (loc?.sellerInfoForPurchaseSlip ??
                                          'Seller Info (For Purchase Slip)')),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0D9488),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        InkWell(
                          onTap: () async {
                            final res = await WalkInCustomerDialog.show(
                              context,
                              initialDetails: walkInCustomerDetails,
                              isSupplier: flow == CashFlow.cashOut,
                            );
                            if (res != null) {
                              setState(() {
                                walkInCustomerDetails = res.isEmpty
                                    ? null
                                    : res;
                              });
                            }
                          },
                          child: const Text(
                            'Edit',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF0D9488),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        InkWell(
                          onTap: () {
                            setState(() => walkInCustomerDetails = null);
                          },
                          child: const Text(
                            'Remove',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Name: ${walkInCustomerDetails!['name'] ?? ''}${walkInCustomerDetails!['father_name']?.isNotEmpty == true ? '  |  S/O: ${walkInCustomerDetails!['father_name']}' : ''}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (walkInCustomerDetails!['cnic']?.isNotEmpty == true ||
                    walkInCustomerDetails!['phone']?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      [
                        if (walkInCustomerDetails!['cnic']?.isNotEmpty == true)
                          'CNIC: ${walkInCustomerDetails!['cnic']}',
                        if (walkInCustomerDetails!['phone']?.isNotEmpty == true)
                          'Phone: ${walkInCustomerDetails!['phone']}',
                      ].join('  |  '),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                if (walkInCustomerDetails!['address']?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Address: ${walkInCustomerDetails!['address']}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () async {
                  final res = await WalkInCustomerDialog.show(
                    context,
                    isSupplier: flow == CashFlow.cashOut,
                  );
                  if (res != null && res.isNotEmpty) {
                    final walkInParty = flow == CashFlow.cashOut
                        ? await PartyDao.getOrCreateWalkInSupplier(
                            currentBusinessId,
                          )
                        : await PartyDao.getOrCreateWalkInCustomer(
                            currentBusinessId,
                          );
                    setState(() {
                      walkInCustomerDetails = res;
                      selectedPartyId = walkInParty['id'] as int;
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 14,
                        color: Color(0xFF0D9488),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        flow == CashFlow.cashIn
                            ? (loc?.addWalkInCustomerInfoBill ??
                                  '+ Add Walk-in Customer Info (For Bill Only)')
                            : (loc?.addWalkInSellerInfoPurchaseSlip ??
                                  '+ Add Walk-in Seller Info (For Purchase Slip)'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF0D9488),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (availableAdvance > 0.01)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.shade300),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet,
                  size: 18,
                  color: Colors.green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Available Advance / Credit: Rs ${CurrencyFormatter.format(availableAdvance)} (Will auto-adjust against this bill)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.green,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _itemsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            loc?.products ?? 'Products',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),

          if (flow == CashFlow.cashOut)
            TextButton.icon(
              onPressed: _showAddProductDialog,
              icon: const Icon(Icons.add),
              label: Text(loc?.addProduct ?? 'Add Product'),
            ),
        ],
      ),
      const SizedBox(height: 8),

      ...items.map(_itemRow),

      TextButton.icon(
        onPressed: _addItem,
        icon: const Icon(Icons.add),
        label: Text(loc?.addItem ?? 'Add Item'),
      ),
    ],
  );

  Widget _itemRow(_ItemRow row) {
    final product = products.firstWhere(
      (p) => p['id'] == row.productId,
      orElse: () => {},
    );

    if (product.isNotEmpty) {
      row.baseUnit = product['unit'];
    }

    return AppCard(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          /// =========================
          /// PRODUCT SELECT
          /// =========================
          InkWell(
            onTap: () async {
              final result = await _searchDialog(
                label: 'Product',
                items: products,
                nameField: 'display_name',
              );

              if (result != null) {
                setState(() {
                  row.productId = result['id'];
                  if (saleCustomFields.isEmpty) {
                    SaleCustomFieldsDao.getFields(currentBusinessId).then((f) {
                      if (f.isNotEmpty && mounted)
                        setState(() => saleCustomFields = f);
                    });
                  }
                  row.baseUnit = result['unit'] ?? 'KG';
                  row.isSubUnitEnabled = result['is_sub_unit_enabled'] == 1;
                  row.subUnit = result['sub_unit']?.toString();
                  row.subUnitConversionRate =
                      (result['conversion_rate'] as num?)?.toDouble() ?? 1.0;
                  row.sellInSubUnit = false;
                  row.saleUnit = row.baseUnit;

                  // Auto-fill price from product defaults
                  final isSale = flow == CashFlow.cashIn;
                  row.defaultCostPrice =
                      (result['cost_price'] as num?)?.toDouble() ?? 0.0;
                  row.defaultBasePrice =
                      (isSale
                              ? result['sale_price']
                              : result['cost_price'] as num)
                          .toDouble();
                  row.price = row.defaultBasePrice;
                  row.priceController.text = row.price > 0
                      ? CurrencyFormatter.formatRaw(row.price)
                      : '';

                  // Default qty to 1 if not already set
                  if (row.saleQty <= 0) {
                    row.saleQty = 1;
                    row.baseQty = 1;
                    row.qtyController.text = '1';
                  }

                  row.supplierId = null;
                  row.batchId = null;
                  row.batches = [];
                  row.suppliers = [];
                });

                if (flow == CashFlow.cashIn) {
                  final suppliers = await StockBatchDao.getSuppliersByProduct(
                    productId: row.productId!,
                  );
                  row.suppliers = suppliers;
                  if (suppliers.isEmpty) {
                    final batches = await StockBatchDao.getAvailableBatches(
                      productId: row.productId!,
                    );
                    row.batches = batches;
                    if (batches.isNotEmpty) {
                      row.batchId = batches.first['id'] as int;
                    }
                  }
                  setState(() {});
                } else {
                  setState(() {
                    row.investors = globalInvestors;
                  });
                }
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: loc?.product ?? 'Product'),
              child: Text(
                row.productId == null
                    ? (AppLocalizations.of(context)?.selectProduct ??
                          'Select Product')
                    : () {
                        final p = products.firstWhere(
                          (p) => p['id'] == row.productId,
                          orElse: () => {'display_name': 'Unknown Product'},
                        );
                        final name = p['display_name'] ?? 'Unknown Product';
                        final stock = p['stock'];

                        if (stock != null) {
                          final formattedStock = StockFormatter.format(
                            (stock as num).toDouble(),
                            p['unit'] ?? 'PCS',
                            isSubUnitEnabled: p['is_sub_unit_enabled'] == 1,
                            conversionRate:
                                (p['conversion_rate'] as num?)?.toDouble() ??
                                1.0,
                            subUnit: p['sub_unit'] ?? '',
                          );
                          return '$name (Stock: $formattedStock)';
                        }
                        return name;
                      }(),
              ),
            ),
          ),

          /// =========================
          /// SALE & PURCHASE ATTRIBUTES (SLIP / INVOICE ONLY - DIRECTLY UNDER PRODUCT)
          /// =========================
          if (saleCustomFields.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (!row.showExtraDetails && row.customFieldValues.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  onTap: () => setState(() => row.showExtraDetails = true),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.add_circle_outline,
                          size: 14,
                          color: Color(0xFF0D9488),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '+ Add ${saleCustomFields.map((f) => f['name']).take(2).join(", ")}${saleCustomFields.length > 2 ? ' & more' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0D9488),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          flow == CashFlow.cashIn
                              ? '(Invoice Only)'
                              : '(Slip Only)',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.dashboard_customize_outlined,
                              size: 15,
                              color: Color(0xFF0D9488),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              flow == CashFlow.cashIn
                                  ? 'Product Sale Attributes (Invoice Only)'
                                  : 'Product Purchase Attributes (Slip Only)',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0D9488),
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () =>
                              setState(() => row.showExtraDetails = false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.visibility_off_outlined,
                                  size: 12,
                                  color: Colors.blueGrey,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Hide',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.blueGrey,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: saleCustomFields.map((f) {
                        final fName = f['name'] as String;
                        final ctrl = row.customFieldControllers.putIfAbsent(
                          fName,
                          () => TextEditingController(
                            text: row.customFieldValues[fName] ?? '',
                          ),
                        );
                        return SizedBox(
                          width: 200,
                          child: AppTextField(
                            controller: ctrl,
                            label: '$fName${f['is_required'] == 1 ? " *" : ""}',
                            hintText: 'Enter $fName',
                            onChanged: (v) {
                              if (v.trim().isEmpty) {
                                row.customFieldValues.remove(fName);
                              } else {
                                row.customFieldValues[fName] = v.trim();
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: 8),

          /// =========================
          /// SUPPLIER SELECT (SALE ONLY)
          /// =========================
          if (!simpleSalesMode &&
              flow == CashFlow.cashIn &&
              row.suppliers.isNotEmpty &&
              !isReservedSale)
            AppDropdown<int>(
              value: row.supplierId,
              label: (AppLocalizations.of(context)?.supplier ?? 'Supplier'),
              items: row.suppliers
                  .map(
                    (s) => DropdownMenuItem<int>(
                      value: s['id'],
                      child: Text(s['name']),
                    ),
                  )
                  .toList(),
              onChanged: (v) async {
                row.supplierId = v;
                row.batchId = null;

                if (v != null) {
                  row.batches = await StockBatchDao.getBatchesForSale(
                    productId: row.productId!,
                    supplierId: v,
                  );
                  if (row.batches.isNotEmpty) {
                    row.batchId = row.batches.first['id'] as int;
                  }
                }

                setState(() {});
              },
            ),

          const SizedBox(height: 8),

          /// =========================
          /// BATCH SELECT
          /// =========================
          if (!simpleSalesMode &&
              flow == CashFlow.cashIn &&
              row.batches.isNotEmpty &&
              !isReservedSale)
            AppDropdown<int>(
              value: row.batchId,
              label: 'Batch / Container',
              items: row.batches.map((b) {
                final veh =
                    (b['vehicle_no'] != null &&
                        b['vehicle_no'].toString().trim().isNotEmpty)
                    ? ' [Veh: ${b['vehicle_no']}]'
                    : '';
                return DropdownMenuItem<int>(
                  value: b['id'],
                  child: Text(
                    '${b['container_no']}$veh (Qty: ${b['remaining_qty']})',
                  ),
                );
              }).toList(),
              onChanged: (v) => setState(() => row.batchId = v),
            ),

          const SizedBox(height: 8),

          /// =========================
          /// GARDER CONVERSION (IRON)
          /// =========================
          if (flow == CashFlow.cashIn && kAllowUnitConversion) ...[
            SwitchListTile(
              title: Text(
                loc?.useUnitConversionCalculator ??
                    'Use Unit Conversion / Calculator',
              ),
              value: row.useConversion,
              onChanged: (v) => setState(() => row.useConversion = v),
            ),
            if (row.useConversion) ...[
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<int>(
                      title: Text(
                        loc?.iron ?? 'Iron',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: 0,
                      // ignore: deprecated_member_use
                      groupValue: row.isIronMode ? 0 : (row.isTRMode ? 1 : -1),
                      // ignore: deprecated_member_use
                      onChanged: (v) => setState(() {
                        row.isIronMode = true;
                        row.isTRMode = false;
                      }),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<int>(
                      title: Text(
                        loc?.trPlastic ?? 'TR/Plastic',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: 1,
                      // ignore: deprecated_member_use
                      groupValue: row.isIronMode ? 0 : (row.isTRMode ? 1 : -1),
                      // ignore: deprecated_member_use
                      onChanged: (v) => setState(() {
                        row.isIronMode = false;
                        row.isTRMode = true;
                      }),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              if (row.isIronMode || row.isTRMode) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                  labelText: loc?.lengthFeet ?? 'Length (Feet)',
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          row.garderLength = double.tryParse(v) ?? 1.0;
                          if (row.isTRMode) {
                            row.saleQty = row.garderLength * row.garderRate;
                            row.baseQty = row.saleQty;
                            row.qtyController.text = row.saleQty
                                .toStringAsFixed(2);
                          }
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                  labelText: loc?.weightFtKg ?? 'Weight/Ft (KG)',
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          row.garderRate = double.tryParse(v) ?? 1.0;
                          if (row.isTRMode) {
                            row.saleQty = row.garderLength * row.garderRate;
                            row.baseQty = row.saleQty;
                            row.qtyController.text = row.saleQty
                                .toStringAsFixed(2);
                          }
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    if (row.isIronMode) {
                      final pieces = row.saleQty;
                      final pricePerPiece = row.price;
                      final totalWeight =
                          pieces * row.garderLength * row.garderRate;
                      final totalAmount = pieces * pricePerPiece;
                      final pricePerKg = totalWeight > 0
                          ? (totalAmount / totalWeight)
                          : 0.0;

                      if (totalWeight > 0) {
                        return Text(
                          'Bill Printout: ${totalWeight.toStringAsFixed(2)} KG @ Rs. ${pricePerKg.toStringAsFixed(3)}/KG\nStock Deducted: ${pieces.toStringAsFixed(0)} Pieces',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }
                    } else if (row.isTRMode) {
                      final totalLength = row.garderLength;
                      final weightPerFt = row.garderRate;
                      final totalWeight = totalLength * weightPerFt;
                      final pricePerKg = row.price;
                      final totalAmount = totalWeight * pricePerKg;
                      final pricePerFt = totalLength > 0
                          ? (totalAmount / totalLength)
                          : 0.0;

                      if (totalWeight > 0) {
                        return Text(
                          'Bill Printout: ${totalWeight.toStringAsFixed(2)} KG @ Rs. ${pricePerKg.toStringAsFixed(2)}/KG\nEffective: Rs. ${pricePerFt.toStringAsFixed(2)}/FT',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }
                    }
                    return const SizedBox();
                  },
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        enabled: false,
                        decoration: InputDecoration(
                          labelText:
                              '${loc?.baseUnit ?? 'Base Unit'} (${row.baseUnit})',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                  labelText: loc?.saleUnit ?? 'Sale Unit',
                        ),
                        onChanged: (v) => row.saleUnit = v,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<bool>(
                        initialValue: row.conversionMultiply,
                        decoration: InputDecoration(
                  labelText: loc?.operation ?? 'Operation',
                        ),
                        items: [
                          DropdownMenuItem(
                            value: true,
                            child: Text(loc?.multiply ?? 'Multiply (×)'),
                          ),
                          DropdownMenuItem(
                            value: false,
                            child: Text(loc?.divide ?? 'Divide (÷)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            row.conversionMultiply = v;
                            row.baseQty = row.useConversion
                                ? (row.conversionMultiply
                                      ? row.saleQty * row.conversionFactor
                                      : row.saleQty / row.conversionFactor)
                                : row.saleQty;
                            setState(() {});
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        decoration: InputDecoration(
                  labelText: loc?.conversionFactor ?? 'Conversion Factor',
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          row.conversionFactor = double.tryParse(v) ?? 1;
                          row.baseQty = row.useConversion
                              ? (row.conversionMultiply
                                    ? row.saleQty * row.conversionFactor
                                    : row.saleQty / row.conversionFactor)
                              : row.saleQty;
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Database Base Quantity = ${row.saleQty} ${row.saleUnit.isEmpty ? "Sale Units" : row.saleUnit} ${row.conversionMultiply ? "×" : "÷"} ${row.conversionFactor} = ${row.baseQty.toStringAsFixed(3)} ${row.baseUnit}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ],

          const SizedBox(height: 8),

          if (InvoiceTemplateConfig.showInvestors &&
              flow == CashFlow.cashOut &&
              row.investors.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: DropdownButtonFormField<int>(
                decoration: InputDecoration(
                  labelText: loc?.fundedByInvestor ?? 'Funded By (Investor)',
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                value: row.investorId,
                items: [
                  DropdownMenuItem<int>(
                    value: null,
                    child: Text(loc?.selfBusiness ?? 'Self (Business)'),
                  ),
                  ...row.investors.map((i) {
                    return DropdownMenuItem<int>(
                      value: i['id'] as int,
                      child: Text(i['name'] as String),
                    );
                  }),
                ],
                onChanged: (v) => setState(() => row.investorId = v),
              ),
            ),

          if (row.productId != null && row.isSubUnitEnabled)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: DropdownButtonFormField<bool>(
                decoration: InputDecoration(
                  labelText: loc?.sellingUnit ?? 'Selling Unit',
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                value: row.sellInSubUnit,
                items: [
                  DropdownMenuItem(value: false, child: Text(row.baseUnit)),
                  if (row.subUnit != null && row.subUnit!.isNotEmpty)
                    DropdownMenuItem(value: true, child: Text(row.subUnit!)),
                ],
                onChanged: (v) {
                  if (v != null && v != row.sellInSubUnit) {
                    setState(() {
                      row.sellInSubUnit = v;
                      row.saleUnit = v ? (row.subUnit ?? '') : row.baseUnit;

                      if (v) {
                        row.price =
                            row.defaultBasePrice / row.subUnitConversionRate;
                      } else {
                        row.price = row.defaultBasePrice;
                      }
                      row.priceController.text = row.price > 0
                          ? CurrencyFormatter.formatRaw(row.price)
                          : '';

                      if (v) {
                        row.baseQty = row.saleQty / row.subUnitConversionRate;
                      } else {
                        row.baseQty = row.saleQty;
                      }
                    });
                  }
                },
              ),
            ),

          /// =========================
          /// QTY & PRICE
          /// =========================
          () {
            // Real-time stock feedback for sale flow
            final isSaleRow = flow == CashFlow.cashIn && !isReservedSale;
            double availableStock = 0.0;
            String stockLabel = '';
            if (isSaleRow && row.productId != null) {
              if (row.batchId != null) {
                final b = row.batches.firstWhere(
                  (x) => x['id'] == row.batchId,
                  orElse: () => <String, dynamic>{},
                );
                availableStock =
                    (b['remaining_qty'] as num?)?.toDouble() ?? 0.0;
                stockLabel = 'Batch #${b['container_no'] ?? ''}';
              } else if (product.isNotEmpty) {
                availableStock = (product['stock'] as num?)?.toDouble() ?? 0.0;
                stockLabel = 'Total Stock';
              }
            }
            final maxAllowedSale = (row.isSubUnitEnabled && row.sellInSubUnit)
                ? availableStock * row.subUnitConversionRate
                : availableStock;
            final isOversellingRow =
                isSaleRow &&
                row.productId != null &&
                row.saleQty > maxAllowedSale;

            final activeUnit =
                (row.isSubUnitEnabled &&
                    row.sellInSubUnit &&
                    row.subUnit != null &&
                    row.subUnit!.isNotEmpty)
                ? row.subUnit!
                : (row.isIronMode ? "PCS" : row.baseUnit);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: row.qtyController,
                        label:
                            'Quantity ${row.productId != null ? "($activeUnit)" : ""}',
                        keyboardType: TextInputType.number,
                        helperText:
                            isSaleRow && row.productId != null && !isOversellingRow
                            ? 'Available ($stockLabel): ${StockFormatter.format(availableStock, row.baseUnit)}'
                            : null,
                        errorText: isOversellingRow
                            ? 'Exceeds $stockLabel! Max: ${maxAllowedSale.toStringAsFixed(2)} $activeUnit'
                            : null,
                        onChanged: (v) {
                          row.saleQty = double.tryParse(v) ?? 0;
                          if (row.isSubUnitEnabled && row.sellInSubUnit) {
                            row.baseQty = row.saleQty / row.subUnitConversionRate;
                          } else {
                            row.baseQty = row.saleQty;
                          }
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppTextField(
                        controller: row.priceController,
                        label:
                            'Unit Price ${row.productId != null ? "per $activeUnit" : ""}',
                        keyboardType: TextInputType.number,
                        onChanged: (v) =>
                            setState(() => row.price = double.tryParse(v) ?? 0),
                      ),
                    ),

                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: () async => _removeItem(row),
                    ),
                  ],
                ),
                if (flow == CashFlow.cashIn && row.productId != null) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () {
                      setState(() {
                        row.useCustomCostRate = !row.useCustomCostRate;
                        if (row.useCustomCostRate &&
                            row.costRateController.text.isEmpty &&
                            row.defaultCostPrice > 0) {
                          row.costRateController.text =
                              CurrencyFormatter.formatRaw(row.defaultCostPrice);
                          row.customCostRate = row.defaultCostPrice;
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 24,
                            width: 24,
                            child: Checkbox(
                              value: row.useCustomCostRate,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) {
                                setState(() {
                                  row.useCustomCostRate = v ?? false;
                                  if (row.useCustomCostRate &&
                                      row.costRateController.text.isEmpty &&
                                      row.defaultCostPrice > 0) {
                                    row.costRateController.text =
                                        CurrencyFormatter.formatRaw(
                                            row.defaultCostPrice);
                                    row.customCostRate = row.defaultCostPrice;
                                  }
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Enter custom buy price for this item',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: row.useCustomCostRate
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey[700],
                              fontWeight: row.useCustomCostRate
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (row.useCustomCostRate) ...[
                    const SizedBox(height: 6),
                    AppTextField(
                      controller: row.costRateController,
                      label: 'Custom Buy / Cost Price',
                      hintText: row.defaultCostPrice > 0
                          ? 'Default: ${CurrencyFormatter.formatRaw(row.defaultCostPrice)}'
                          : 'Enter buy price',
                      helperText:
                          'Profit will be calculated from this buy price instead of purchase rate',
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        row.customCostRate = double.tryParse(v.trim());
                      },
                    ),
                  ],
                ],
              ],
            );
          }(),
        ],
      ),
    );
  }

  Widget _paidAmountField() {
    final hasTransport = (double.tryParse(transportCtrl.text) ?? 0) > 0;
    final hasLabour = (double.tryParse(labourCtrl.text) ?? 0) > 0;
    final isPurchase = flow == CashFlow.cashOut;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: transportCtrl,
                label:
                    (AppLocalizations.of(context)?.transportCharges ??
                    'Transport Charges'),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(
                controller: labourCtrl,
                label:
                    (AppLocalizations.of(context)?.labourCharges ??
                    'Labour Charges'),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        if (isPurchase && (hasTransport || hasLabour)) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasTransport)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      loc?.deductTransportFromSupplierBill ??
                          'Deduct Transport from Supplier Bill (Paid on Supplier\'s behalf)',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: transportBorneBySupplier
                        ? Text(
                            loc?.transportAdjustedInSupplierLedger ??
                                'Will be credited as paid/adjusted in supplier ledger and excluded from company expenses.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF1E40AF),
                            ),
                          )
                        : null,
                    value: transportBorneBySupplier,
                    activeColor: const Color(0xFF1152D4),
                    onChanged: (val) {
                      setState(() => transportBorneBySupplier = val ?? false);
                    },
                  ),
                if (hasLabour)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      loc?.deductLabourFromSupplierBill ??
                          'Deduct Labour from Supplier Bill (Paid on Supplier\'s behalf)',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: labourBorneBySupplier
                        ? Text(
                            loc?.transportAdjustedInSupplierLedger ??
                                'Will be credited as paid/adjusted in supplier ledger and excluded from company expenses.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF1E40AF),
                            ),
                          )
                        : null,
                    value: labourBorneBySupplier,
                    activeColor: const Color(0xFF1152D4),
                    onChanged: (val) {
                      setState(() => labourBorneBySupplier = val ?? false);
                    },
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        AppTextField(
          label: flow == CashFlow.cashIn
              ? (loc?.receivedAmount ?? 'Received Amount')
              : (loc?.paidAmount ?? 'Paid Amount'),
          keyboardType: TextInputType.number,
          onChanged: (v) =>
              setState(() => paidAmount = double.tryParse(v) ?? 0),
        ),
      ],
    );
  }

  Widget _discountSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: discountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: isDiscountPercent
                      ? (loc?.discountPercentLabel ?? 'Discount (%)')
                      : (loc?.discountAmountLabel ?? 'Discount (Rs)'),
                  prefixIcon: Icon(
                    isDiscountPercent ? Icons.percent : Icons.discount,
                  ),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            ToggleButtons(
              isSelected: [!isDiscountPercent, isDiscountPercent],
              onPressed: (index) {
                setState(() {
                  isDiscountPercent = index == 1;
                });
              },
              borderRadius: BorderRadius.circular(8),
              children: const [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Rs'),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('%'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _paymentSection() {
    return AppSegmentedButton<PaymentType>(
      selected: {payment},
      segments: [
        ButtonSegment(
          value: PaymentType.cash,
          label: Text(loc?.cashInHand ?? 'Cash (Hand)'),
          icon: Icon(Icons.payments_outlined),
        ),
        ButtonSegment(
          value: PaymentType.credit,
          label: Text(loc?.bankAccount ?? 'Bank Account'),
          icon: Icon(Icons.account_balance_outlined),
        ),
      ],
      onSelectionChanged: (value) {
        setState(() => payment = value);
      },
    );
  }

  Widget _paymentDetailsSection() {
    if (payment != PaymentType.credit) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_rounded,
                color: Color(0xFF4F46E5),
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                loc?.selectBankAccount ?? 'Select Bank Account',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (bankAccounts.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Text(
                loc?.noBankAccountsRegisteredDesc ??
                    'No bank accounts registered. Please configure bank accounts in Bank screen.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: bankCtrl,
              label: loc?.bankName ?? 'Bank Name',
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: accountCtrl,
              label: loc?.accountNumber ?? 'Account Number',
            ),
          ] else ...[
            DropdownButtonFormField<int>(
              value:
                  selectedBankAccountId != null &&
                      bankAccounts.any((b) => b['id'] == selectedBankAccountId)
                  ? selectedBankAccountId
                  : bankAccounts.first['id'] as int,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: loc?.chooseBank ?? 'Choose Bank',
                prefixIcon: const Icon(Icons.account_balance, size: 20),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                fillColor: Colors.white,
                filled: true,
              ),
              items: bankAccounts.map((b) {
                final bName = b['bank_name'] ?? 'Bank';
                final accTitle = b['account_title'] ?? '';
                final accNo = b['account_number'] ?? '';
                final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
                return DropdownMenuItem<int>(
                  value: b['id'] as int,
                  child: Text(
                    '$bName - $accTitle ($accNo) [Bal: Rs ${CurrencyFormatter.format(bal)}]',
                    style: const TextStyle(fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() {
                    selectedBankAccountId = v;
                    final acc = bankAccounts.firstWhere(
                      (b) => b['id'] == v,
                      orElse: () => {},
                    );
                    bankCtrl.text = acc['bank_name']?.toString() ?? '';
                    accountCtrl.text = acc['account_number']?.toString() ?? '';
                  });
                }
              },
            ),
          ],
          const SizedBox(height: 8),
          AppTextField(
            controller: refCtrl,
            label: loc?.chequeRefNoOptional ?? 'Cheque / Ref No. (Optional)',
          ),
        ],
      ),
    );
  }
}

/* ========================= ITEM MODEL ========================= */

class _ItemRow {
  int? productId;

  bool isSubUnitEnabled = false;
  String? subUnit;
  double subUnitConversionRate = 1.0;
  bool sellInSubUnit = false;
  double defaultBasePrice = 0;
  double defaultCostPrice = 0;
  bool useCustomCostRate = false;
  double? customCostRate;

  // 🔥 NEW
  int? supplierId;
  int? batchId;
  int? investorId;

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];
  List<Map<String, dynamic>> investors = [];

  bool useConversion = false;
  bool isIronMode = false;
  bool isTRMode = false;

  String baseUnit = 'KG';
  String saleUnit = '';

  double conversionFactor = 1;
  bool conversionMultiply = true;
  double garderLength = 1.0;
  double garderRate = 1.0;

  double saleQty = 0;
  double baseQty = 0;
  double price = 0;
  String? serialNo;
  String? modelNote;
  bool showExtraDetails = true;
  Map<String, String> customFieldValues = {};

  late TextEditingController qtyController;
  late TextEditingController priceController;
  late TextEditingController costRateController;
  final Map<String, TextEditingController> customFieldControllers = {};

  _ItemRow() {
    qtyController = TextEditingController();
    priceController = TextEditingController();
    costRateController = TextEditingController();
  }

  double get total => saleQty * price;

  void dispose() {
    qtyController.dispose();
    priceController.dispose();
    costRateController.dispose();
    for (final c in customFieldControllers.values) {
      c.dispose();
    }
  }
}
