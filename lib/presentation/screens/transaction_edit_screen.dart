import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';

import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/data/daos/sale_custom_fields_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

import 'package:inventory_management_system/data/models/edit_item_row.dart';
import 'package:inventory_management_system/data/models/transaction_charge.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_secret_password_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/walkin_customer_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';

import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';

class TransactionEditScreen extends StatefulWidget {
  const TransactionEditScreen({super.key});

  @override
  State<TransactionEditScreen> createState() => _TransactionEditScreenState();
}

class _TransactionEditScreenState extends State<TransactionEditScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  late int businessId;
  bool simpleSalesMode = false;

  bool loading = true;
  late int transactionId;

  String txType = 'sale';
  String? saleMode;
  String? saleStatus;

  int? selectedPartyId;
  Map<String, String>? walkInCustomerDetails;
  List<Map<String, dynamic>> saleCustomFields = [];

  final billNoCtrl = TextEditingController();
  final vehicleNoCtrl = TextEditingController();

  final paidCtrl = TextEditingController();

  final bankCtrl = TextEditingController();
  final accountCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  final transportCtrl = TextEditingController();
  final labourCtrl = TextEditingController();
  final discountCtrl = TextEditingController();
  bool isDiscountPercent = false;
  bool transportBorneBySupplier = false;
  bool labourBorneBySupplier = false;

  DateTime paymentDate = DateTime.now();

  String paymentType = 'cash';

  List<Map<String, dynamic>> parties = [];
  List<Map<String, dynamic>> products = [];

  final List<EditItemRow> items = [];

  bool _loaded = false;
  double initialPaidAmount = 0.0;
  double initialTotal = 0.0;

  double get totalAmount {
    return items.fold(0.0, (sum, row) {
      final q = double.tryParse(row.qtyCtrl.text) ?? 0.0;
      final p = double.tryParse(row.priceCtrl.text) ?? 0.0;
      return sum + (q * p);
    });
  }

  double get supplierAdjustedCharges {
    if (txType != 'purchase') return 0.0;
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

  double get grandTotal => totalAmount - calculatedDiscount;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;

    transactionId = ModalRoute.of(context)!.settings.arguments as int;

    _load();
  }

  Future<void> _load() async {
    final isSalesman = await UserDao.isSalesman();
    if (isSalesman) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.editingRestrictedForSalesmen ??
                  'Editing transactions is restricted for Salesmen. Please contact the Super Admin.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      }
      return;
    }

    businessId = await UserDao.getActiveBusinessId();
    final features = await BusinessSettingsDao.getFeatures(businessId);
    final simpleModeFeature = features.firstWhere(
      (f) => f['feature_name'] == 'simple_sales_mode',
      orElse: () => {'enabled': 0},
    );
    simpleSalesMode = simpleModeFeature['enabled'] == 1;

    final tx = await TransactionDao.getTransactionWithItems(transactionId);

    txType = tx['type'];
    saleMode = tx['sale_mode'];
    saleStatus = tx['sale_status'];

    selectedPartyId = tx['party_id'];

    billNoCtrl.text = tx['bill_no'] ?? '';
    vehicleNoCtrl.text = tx['vehicle_no']?.toString() ?? '';

    initialPaidAmount = (tx['paid_amount'] as num?)?.toDouble() ?? 0.0;
    initialTotal = (tx['total'] as num?)?.toDouble() ?? 0.0;

    paidCtrl.text = initialPaidAmount.toString();

    paymentType = tx['payment_type'] ?? 'cash';

    final discountVal = (tx['discount'] as num?)?.toDouble() ?? 0.0;
    final discountPerc = (tx['discount_percent'] as num?)?.toDouble() ?? 0.0;

    if (discountPerc > 0) {
      isDiscountPercent = true;
      discountCtrl.text = discountPerc.toString();
    } else if (discountVal > 0) {
      isDiscountPercent = false;
      discountCtrl.text = discountVal.toString();
    } else {
      // Migrate old item-level discounts
      double oldItemDiscounts = 0.0;
      for (final i in tx['items']) {
        final dType = i['discount_type'] ?? 'percent';
        final dVal = (i['discount_value'] as num?)?.toDouble() ?? 0.0;
        if (dVal > 0) {
          final q = (i['quantity'] as num).toDouble();
          final p = (i['price'] as num).toDouble();
          if (dType == 'percent') {
            oldItemDiscounts += (q * p * dVal) / 100;
          } else {
            oldItemDiscounts += dVal;
          }
        }
      }
      if (oldItemDiscounts > 0) {
        isDiscountPercent = false;
        discountCtrl.text = oldItemDiscounts.toStringAsFixed(2);
      }
    }

    paymentDate =
        DateTime.tryParse(tx['transaction_date'] ?? tx['payment_date'] ?? '') ??
        DateTime.now();

    bankCtrl.text = tx['bank_name'] ?? '';
    accountCtrl.text = tx['account'] ?? '';
    refCtrl.text = tx['ref'] ?? '';

    products = await ProductDao.getAll(businessId: businessId);

    parties = await PartyDao.getByType(
      businessId: businessId,
      type: txType == 'sale' ? 'customer' : 'supplier',
    );

    saleCustomFields = await SaleCustomFieldsDao.getFields(businessId);

    final rawCustomerDetails = tx['customer_details'];
    if (rawCustomerDetails != null &&
        rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final decoded = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        walkInCustomerDetails = Map<String, String>.from(
          decoded.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
        );
      } catch (e) {
        debugPrint(
          'Error parsing customer_details in TransactionEditScreen: $e',
        );
      }
    }

    if (walkInCustomerDetails == null && selectedPartyId != null) {
      final initialParty = parties.firstWhere(
        (p) => p['id'] == selectedPartyId,
        orElse: () => <String, dynamic>{},
      );
      final pName = initialParty['name']?.toString().trim() ?? '';
      if (pName.isNotEmpty && !pName.toLowerCase().contains('walk-in')) {
        walkInCustomerDetails = {
          'name': pName,
          'father_name': initialParty['father_name']?.toString().trim() ?? '',
          'cnic': initialParty['cnic']?.toString().trim() ?? '',
          'phone': initialParty['phone']?.toString().trim() ?? '',
          'address': initialParty['address']?.toString().trim() ?? '',
        };
      }
    }

    final charges = await TransactionDao.getTransactionCharges(transactionId);

    for (final c in charges) {
      if (c['charge_type'] == 'transport') {
        transportCtrl.text = (c['amount'] ?? 0).toString();
        transportBorneBySupplier = c['borne_by'] == 'supplier';
      }

      if (c['charge_type'] == 'labour') {
        labourCtrl.text = (c['amount'] ?? 0).toString();
        labourBorneBySupplier = c['borne_by'] == 'supplier';
      }
    }

    items.clear();

    for (final i in tx['items']) {
      final sq = (i['quantity'] as num).toDouble();
      final bq = (i['base_quantity'] as num?)?.toDouble() ?? sq;
      final usedConv = (sq != bq) && sq > 0;
      double uiQty = sq;
      double uiPrice = (i['price'] as num).toDouble();
      double len = (i['unit_length'] as num?)?.toDouble() ?? 1.0;
      double rate = (i['weight_per_unit'] as num?)?.toDouble() ?? 1.0;
      bool isMultiply = true;
      double fact = 1.0;
      bool isIronMode = false;
      bool isTRMode = false;

      if (i['sale_unit'] == 'KG' &&
          (i['base_unit'] == 'PCS' || i['base_unit'] == '')) {
        isIronMode = true;
        uiQty = bq;
        final totalWeight = sq;
        if (uiQty > 0) {
          if (len == 1.0 && rate == 1.0) {
            // Legacy fallback: reconstruct rate if both are defaults
            rate = totalWeight / uiQty;
          }
          uiPrice = uiPrice * (totalWeight / uiQty); // price per piece
        }
      } else if (i['sale_unit'] == 'KG' &&
          i['base_unit'] == 'KG' &&
          (len > 1.0 || rate > 1.0)) {
        isTRMode = true;
        uiQty = sq; // Total weight in KG
        uiPrice = (i['price'] as num).toDouble();
      } else if (usedConv) {
        isIronMode = false;
        if (bq >= sq) {
          isMultiply = true;
          fact = bq / sq;
        } else {
          isMultiply = false;
          if (bq > 0) fact = sq / bq;
        }
      }

      Map<String, String> itemCustomFields = {};
      final rawCustom = i['custom_attributes'];
      if (rawCustom != null && rawCustom.toString().trim().isNotEmpty) {
        try {
          final decoded = (rawCustom is Map)
              ? Map<String, dynamic>.from(rawCustom)
              : jsonDecode(rawCustom.toString());
          itemCustomFields = Map<String, String>.from(
            decoded.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
          );
        } catch (e) {
          debugPrint(
            'Error parsing item custom_attributes in TransactionEditScreen: $e',
          );
        }
      }
      final itemSerial = i['serial_no']?.toString();

      final row = EditItemRow(
        itemId: i['item_id'],
        productId: i['product_id'],
        batchId: i['batch_id'],
        saleQty: uiQty,
        baseQty: bq,
        price: uiPrice,
        customCostRate: (i['cost_rate'] as num?)?.toDouble(),
        saleUnit: i['sale_unit'] ?? '',
        baseUnit: i['base_unit'] ?? '',
        useConversion: usedConv,
        isIronMode: isIronMode,
        isTRMode: isTRMode,
        conversionMultiply: isMultiply,
        conversionFactor: fact,
        garderLength: len,
        garderRate: rate,
        isReleased: saleMode == 'RESERVED' && i['batch_id'] != null,
        initialCustomFields: itemCustomFields,
        serialNo: itemSerial,
      );

      // Load sub unit info
      if (row.productId != null) {
        final product = products.firstWhere(
          (p) => p['id'] == row.productId,
          orElse: () => <String, dynamic>{},
        );
        if (product.isNotEmpty) {
          row.isSubUnitEnabled = product['is_sub_unit_enabled'] == 1;
          row.subUnit = product['sub_unit']?.toString();
          row.subUnitConversionRate =
              (product['conversion_rate'] as num?)?.toDouble() ?? 1.0;
          row.defaultBasePrice =
              (txType == 'sale'
                      ? product['sale_price']
                      : product['cost_price'] as num?)
                  ?.toDouble() ??
              0.0;
          if (row.isSubUnitEnabled && row.saleUnit == row.subUnit) {
            row.sellInSubUnit = true;
            row.useConversion = false;
          }
        }
      }

      // Load metadata for existing items
      if (txType == 'sale' && row.productId != null) {
        row.suppliers = List<Map<String, dynamic>>.from(
          await StockBatchDao.getSuppliersByProduct(productId: row.productId!),
        );

        if (row.batchId != null) {
          final db = await DatabaseHelper.instance.database;
          final batchRes = await db.query(
            'stock_batches',
            where: 'id = ?',
            whereArgs: [row.batchId],
            limit: 1,
          );
          if (batchRes.isNotEmpty) {
            row.supplierId = batchRes.first['supplier_id'] as int?;
            if (row.supplierId != null) {
              row.batches = List<Map<String, dynamic>>.from(
                await StockBatchDao.getBatchesForSale(
                  productId: row.productId!,
                  supplierId: row.supplierId!,
                ),
              );

              // Ensure current batch is in the list
              if (!row.batches.any((b) => b['id'] == row.batchId)) {
                final b = batchRes.first;
                row.batches.add({
                  'id': b['id'],
                  'container_no': b['container_no'],
                  'remaining_qty': b['remaining_qty'],
                });
              }

              // Ensure current supplier is in the suppliers list
              if (!row.suppliers.any((s) => s['id'] == row.supplierId)) {
                final supRes = await db.query(
                  'parties',
                  where: 'id = ?',
                  whereArgs: [row.supplierId],
                  limit: 1,
                );
                if (supRes.isNotEmpty) {
                  row.suppliers.add({
                    'id': supRes.first['id'],
                    'name': supRes.first['name'],
                  });
                }
              }
            }
          }
        }
      }

      items.add(row);
    }

    setState(() => loading = false);

    if (initialPaidAmount >= initialTotal && initialTotal > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'This transaction is fully paid. You cannot lower the total below Rs ${CurrencyFormatter.format(initialPaidAmount)}.',
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      });
    }
  }

  /* ================= SAVE ================= */

  Future<void> _save() async {
    final ok = await AppSecretPasswordDialog.confirm(context);
    if (!ok) return;

    try {
      final charges = <TransactionCharge>[];
      if (selectedPartyId == null) {
        throw Exception(loc?.selectParty ?? 'Select a party');
      }

      if (items.isEmpty) {
        throw Exception(loc?.addAtLeastOneItem ?? 'Add at least one item');
      }

      final transport = double.tryParse(transportCtrl.text);
      if (transport != null && transport > 0) {
        charges.add(
          TransactionCharge(
            type: 'transport',
            amount: transport,
            borneBy: txType == 'sale'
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
            borneBy: txType == 'sale'
                ? 'customer'
                : (labourBorneBySupplier ? 'supplier' : 'company'),
          ),
        );
      }

      final newItems = items.map((e) {
        final qty = double.tryParse(e.qtyCtrl.text) ?? 0;
        final price = double.tryParse(e.priceCtrl.text) ?? 0;

        if (e.productId == null) {
          throw Exception(loc?.productNotSelected ?? 'Product not selected');
        }

        if (qty <= 0) {
          throw Exception(
            loc?.quantityGreaterThanZero ??
                'Quantity must be greater than zero',
          );
        }

        if (price <= 0) {
          throw Exception(
            loc?.priceGreaterThanZero ?? 'Price must be greater than zero',
          );
        }

        if (!simpleSalesMode &&
            txType == 'sale' &&
            e.batchId == null &&
            e.batches.isNotEmpty) {
          // 🔥 NEW FLOW: Robust check for reserved sales.
          // Case-insensitive and handles nulls safely.
          final String currentMode = saleMode?.toUpperCase() ?? '';
          final String currentStatus = saleStatus?.toUpperCase() ?? '';

          final bool isReserved =
              currentMode == 'RESERVED' || currentStatus == 'RESERVED';

          if (!isReserved) {
            throw Exception(
              loc?.batchMustBeSelectedForSale ??
                  'Batch must be selected for sale',
            );
          }
        }

        double dbQty = qty;
        double dbBaseQty = qty;
        double dbPrice = price;
        String sUnit = e.saleUnit;
        String bUnit = e.baseUnit;

        if (e.isSubUnitEnabled &&
            e.sellInSubUnit &&
            e.subUnitConversionRate > 0) {
          dbQty = qty;
          dbBaseQty = qty / e.subUnitConversionRate;
          dbPrice = price;
          sUnit = (e.subUnit != null && e.subUnit!.isNotEmpty)
              ? e.subUnit!
              : e.saleUnit;
          bUnit = e.baseUnit;
        } else if (e.useConversion) {
          if (e.isIronMode) {
            final weightPerPiece = e.garderLength * e.garderRate;
            if (weightPerPiece > 0) {
              dbQty = qty * weightPerPiece;
              dbBaseQty = qty;
              dbPrice = price / weightPerPiece;
              sUnit = 'KG';
              bUnit = 'PCS';
            }
          } else if (e.isTRMode) {
            dbQty = qty; // Already KG
            dbBaseQty = qty; // Already KG
            dbPrice = price;
            sUnit = 'KG';
            bUnit = 'KG';
          } else {
            dbBaseQty = e.conversionMultiply
                ? qty * e.conversionFactor
                : qty / e.conversionFactor;
          }
        }

        String? customAttributesJson;
        String? resolvedSerial = e.serialNo;
        if (e.customFieldValues.isNotEmpty) {
          customAttributesJson = jsonEncode(e.customFieldValues);
          resolvedSerial = e.customFieldValues.entries
              .map((entry) => "${entry.key}: ${entry.value}")
              .join(' | ');
        }

        double? finalCostRate;
        if (e.useCustomCostRate) {
          final enteredCost =
              double.tryParse(e.costRateCtrl.text.trim()) ?? e.customCostRate;
          if (enteredCost != null && enteredCost > 0) {
            finalCostRate = enteredCost;
          }
        }

        return {
          'product_id': e.productId!,
          'batch_id': e.batchId,
          'quantity': dbQty,
          'base_quantity': dbBaseQty,
          'price': dbPrice,
          'cost_rate': finalCostRate,
          'sale_unit': sUnit,
          'base_unit': bUnit,
          'unit_length': (e.isIronMode || e.isTRMode) ? e.garderLength : 1.0,
          'weight_per_unit': (e.isIronMode || e.isTRMode) ? e.garderRate : 1.0,
          'serial_no': resolvedSerial,
          'custom_attributes': customAttributesJson,
        };
      }).toList();

      final itemTotal = items.fold<double>(0, (sum, i) {
        final qty = double.tryParse(i.qtyCtrl.text) ?? 0;
        final price = double.tryParse(i.priceCtrl.text) ?? 0;
        return sum + (qty * price);
      });

      final chargesTotal = charges.fold<double>(0.0, (sum, c) => sum + c.amount);
      final newTotal = itemTotal - calculatedDiscount + (txType == 'sale' ? chargesTotal : 0.0);

      if (newTotal < initialPaidAmount) {
        throw Exception(
          loc?.newTotalCannotBeLessThanPaid ??
              'New total cannot be less than the already paid amount. Please adjust payments in the party ledger first.',
        );
      }

      final newBillNo = billNoCtrl.text.trim();
      final duplicateExists = await TransactionDao.billExists(
        businessId: businessId,
        billNo: newBillNo,
        type: txType,
        excludeTransactionId: transactionId,
      );
      if (duplicateExists) {
        throw Exception(
          loc?.billAlreadyExistsChooseUnique ??
              'Bill #$newBillNo already exists. Please choose a unique bill number.',
        );
      }

      final paidAmount = double.tryParse(paidCtrl.text.trim()) ?? 0;

      await TransactionService.updateTransaction(
        transactionId: transactionId,
        newItems: newItems,
        newTotal: newTotal,
        discount: calculatedDiscount,
        discountPercent: isDiscountPercent
            ? (double.tryParse(discountCtrl.text) ?? 0.0)
            : 0.0,
        newBillNo: newBillNo,
        newPartyId: selectedPartyId!,
        vehicleNo: txType == 'purchase' && vehicleNoCtrl.text.trim().isNotEmpty
            ? vehicleNoCtrl.text.trim()
            : null,
        charges: charges,
        paidAmount: paidAmount,
        paymentDate: paymentDate,
        paymentTypeStr: paymentType,
        businessId: businessId,
        bank: bankCtrl.text.trim().isEmpty ? null : bankCtrl.text.trim(),
        account: accountCtrl.text.trim().isEmpty
            ? null
            : accountCtrl.text.trim(),
        ref: refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
        customerDetails:
            (walkInCustomerDetails != null && walkInCustomerDetails!.isNotEmpty)
            ? jsonEncode(walkInCustomerDetails)
            : null,
      );

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      AppLogger.e('Exception: $e', e);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    billNoCtrl.dispose();
    paidCtrl.dispose();
    bankCtrl.dispose();
    accountCtrl.dispose();
    refCtrl.dispose();
    transportCtrl.dispose();
    labourCtrl.dispose();

    for (final i in items) {
      i.dispose();
    }

    super.dispose();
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
                        prefixIcon: const Icon(Icons.search),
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
                                      '${loc?.stock ?? 'Stock'}: $formattedStock',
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

  /* ================= UI ================= */

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 900;
        final selectedParty = parties.firstWhere(
          (p) => p['id'] == selectedPartyId,
          orElse: () => <String, dynamic>{},
        );
        final selectedPartyName = selectedParty['name']?.toString() ?? '';
        final isWalkInParty = selectedPartyName.toLowerCase().contains(
          'walk-in',
        );

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(
                    (AppLocalizations.of(context)?.editTransaction ??
                        'Edit Transaction'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.dashboard),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.dashboard),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ListView(
                    children: [
                      if (showSidebar) ...[
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Text(
                              (AppLocalizations.of(context)?.editTransaction ??
                                  'Edit Transaction'),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],

                      const SizedBox(height: 16),

                      /// 📅 TRANSACTION DATE PICKER (TOP)
                      InkWell(
                        onTap: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: paymentDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (d != null) setState(() => paymentDate = d);
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText:
                                (AppLocalizations.of(
                                  context,
                                )?.transactionDate ??
                                'Transaction Date'),
                            prefixIcon: const Icon(Icons.calendar_today),
                          ),
                          child: Text(
                            paymentDate.toIso8601String().split('T').first,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      /// PARTY
                      InkWell(
                        onTap: () async {
                          final result = await _searchDialog(
                            label: txType == 'sale'
                                ? (AppLocalizations.of(context)?.customer ??
                                      'Customer')
                                : (AppLocalizations.of(context)?.supplier ??
                                      'Supplier'),
                            items: parties,
                          );

                          if (result != null) {
                            setState(() {
                              selectedPartyId = result['id'];
                              final name =
                                  result['name']?.toString().trim() ?? '';
                              final isGeneric = name.toLowerCase().contains(
                                'walk-in',
                              );
                              if (isGeneric) {
                                walkInCustomerDetails = null;
                              } else {
                                // Auto-fill party details. If any detail is not saved, leave it empty.
                                walkInCustomerDetails = {
                                  'name': name,
                                  'father_name':
                                      result['father_name']
                                          ?.toString()
                                          .trim() ??
                                      '',
                                  'cnic':
                                      result['cnic']?.toString().trim() ?? '',
                                  'phone':
                                      result['phone']?.toString().trim() ?? '',
                                  'address':
                                      result['address']?.toString().trim() ??
                                      '',
                                };
                              }
                            });
                          }
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: txType == 'sale'
                                ? (AppLocalizations.of(context)?.customer ??
                                      'Customer')
                                : (AppLocalizations.of(context)?.supplier ??
                                      'Supplier'),
                          ),
                          child: Text(
                            selectedPartyId == null
                                ? 'Select ${txType == 'sale' ? (loc?.customer ?? 'Customer') : (loc?.supplier ?? 'Supplier')}'
                                : (isWalkInParty &&
                                          walkInCustomerDetails != null &&
                                          walkInCustomerDetails!['name']
                                                  ?.isNotEmpty ==
                                              true
                                      ? '${walkInCustomerDetails!['name']} (${loc?.walkIn ?? 'Walk-in'})'
                                      : selectedPartyName),
                            style: TextStyle(
                              color: selectedPartyId == null
                                  ? Colors.grey
                                  : Theme.of(
                                      context,
                                    ).textTheme.bodyMedium!.color,
                            ),
                          ),
                        ),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                            ? (txType == 'sale'
                                                  ? 'Walk-in Customer Details (Invoice Only)'
                                                  : 'Walk-in Seller Details (Purchase Slip Only)')
                                            : (txType == 'sale'
                                                  ? 'Customer Info (For Invoice)'
                                                  : 'Seller Info (For Purchase Slip)'),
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
                                          final res =
                                              await WalkInCustomerDialog.show(
                                                context,
                                                initialDetails:
                                                    walkInCustomerDetails,
                                                isSupplier:
                                                    txType == 'purchase',
                                              );
                                          if (res != null) {
                                            setState(
                                              () => walkInCustomerDetails =
                                                  res.isEmpty ? null : res,
                                            );
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFCCFBF1),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: const Text(
                                            'Edit',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF0D9488),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      InkWell(
                                        onTap: () => setState(
                                          () => walkInCustomerDetails = null,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            'Remove',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.red.shade700,
                                              fontWeight: FontWeight.bold,
                                            ),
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
                              if (walkInCustomerDetails!['cnic']?.isNotEmpty ==
                                      true ||
                                  walkInCustomerDetails!['phone']?.isNotEmpty ==
                                      true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    [
                                      if (walkInCustomerDetails!['cnic']
                                              ?.isNotEmpty ==
                                          true)
                                        '${loc?.cnic ?? 'CNIC'}: ${walkInCustomerDetails!['cnic']}',
                                      if (walkInCustomerDetails!['phone']
                                              ?.isNotEmpty ==
                                          true)
                                        '${loc?.phone ?? 'Phone'}: ${walkInCustomerDetails!['phone']}',
                                    ].join('  |  '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              if (walkInCustomerDetails!['address']
                                      ?.isNotEmpty ==
                                  true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    '${loc?.address ?? 'Address'}: ${walkInCustomerDetails!['address']}',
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
                          padding: const EdgeInsets.only(top: 8),
                          child: InkWell(
                            onTap: () async {
                              final res = await WalkInCustomerDialog.show(
                                context,
                                isSupplier: txType == 'purchase',
                              );
                              if (res != null && res.isNotEmpty) {
                                final walkInParty = txType == 'purchase'
                                    ? await PartyDao.getOrCreateWalkInSupplier(
                                        businessId,
                                      )
                                    : await PartyDao.getOrCreateWalkInCustomer(
                                        businessId,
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
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.person_add_alt_1_outlined,
                                    size: 15,
                                    color: Color(0xFF0D9488),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    txType == 'purchase'
                                        ? '+ Add Walk-in Seller Info (For Purchase Slip)'
                                        : '+ Add Walk-in Customer Info (For Bill Only)',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0D9488),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      const SizedBox(height: 16),

                      /// BILL / BATCH & VEHICLE
                      if (txType == 'purchase')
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
                                        AppLocalizations.of(
                                          context,
                                        )?.vehicleNoExample ??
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
                                        AppLocalizations.of(
                                          context,
                                        )?.vehicleNoExample ??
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
                          label:
                              (AppLocalizations.of(context)?.billNumber ??
                              'Bill Number'),
                          prefixIcon: const Icon(Icons.receipt_long, size: 20),
                        ),

                      const SizedBox(height: 16),

                      /// CHARGES
                      LayoutBuilder(
                        builder: (context, c) {
                          if (c.maxWidth < 450) {
                            return Column(
                              children: [
                                AppTextField(
                                  controller: transportCtrl,
                                  label:
                                      (AppLocalizations.of(
                                        context,
                                      )?.transportCharges ??
                                      'Transport Charges'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                                const SizedBox(height: 12),
                                AppTextField(
                                  controller: labourCtrl,
                                  label:
                                      (AppLocalizations.of(
                                        context,
                                      )?.labourCharges ??
                                      'Labour Charges'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(
                                child: AppTextField(
                                  controller: transportCtrl,
                                  label:
                                      (AppLocalizations.of(
                                        context,
                                      )?.transportCharges ??
                                      'Transport Charges'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: AppTextField(
                                  controller: labourCtrl,
                                  label:
                                      (AppLocalizations.of(
                                        context,
                                      )?.labourCharges ??
                                      'Labour Charges'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (txType == 'purchase' &&
                          ((double.tryParse(transportCtrl.text) ?? 0) > 0 ||
                              (double.tryParse(labourCtrl.text) ?? 0) > 0)) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if ((double.tryParse(transportCtrl.text) ?? 0) >
                                  0)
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
                                          loc?.deductTransportDesc ??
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
                                    setState(
                                      () => transportBorneBySupplier =
                                          val ?? false,
                                    );
                                  },
                                ),
                              if ((double.tryParse(labourCtrl.text) ?? 0) > 0)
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
                                          loc?.deductLabourDesc ??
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
                                    setState(
                                      () =>
                                          labourBorneBySupplier = val ?? false,
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: paidCtrl,
                        label:
                            (AppLocalizations.of(context)?.paidAmount ??
                            'Paid Amount'),
                        keyboardType: TextInputType.number,
                      ),

                      const SizedBox(height: 16),

                      /// ITEMS
                      ...items.map(
                        (row) => KeyedSubtree(
                          key: ValueKey(row),
                          child: _itemRow(row),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.add),
                          label: Text(
                            AppLocalizations.of(context)?.addItem ?? 'Add Item',
                          ),
                          onPressed: () {
                            setState(() {
                              items.add(
                                EditItemRow(
                                  itemId: null,
                                  productId: null,
                                  batchId: null,
                                  saleQty: 0,
                                  baseQty: 0,
                                  price: 0,
                                  saleUnit: '',
                                  baseUnit: '',
                                ),
                              );
                            });
                          },
                        ),
                      ),

                      const SizedBox(height: 24),
                      if (txType == 'sale' &&
                          InvoiceTemplateConfig.showProductDiscount)
                        _discountSection(),
                      if (txType == 'sale' &&
                          InvoiceTemplateConfig.showProductDiscount &&
                          calculatedDiscount > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Discount: -Rs ${calculatedDiscount.toStringAsFixed(2)}${isDiscountPercent ? " (${discountCtrl.text.trim()}%)" : ""}',
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),

                      AppButton(
                        text:
                            (AppLocalizations.of(context)?.updateTransaction ??
                            'Update Transaction'),
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
                      ? 'Discount (%)'
                      : 'Discount (Rs)',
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
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Rs'),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('%'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  int? supplierId;

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];

  Widget _itemRow(EditItemRow row) {
    final activeUnit =
        (row.isSubUnitEnabled &&
            row.sellInSubUnit &&
            row.subUnit != null &&
            row.subUnit!.isNotEmpty)
        ? row.subUnit!
        : (row.isIronMode ? "PCS" : row.baseUnit);

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          /// REMOVE
          if (!row.isReleased)
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                icon: Icon(
                  Icons.close,
                  color: Theme.of(context).colorScheme.error,
                ),
                onPressed: () {
                  setState(() {
                    row.dispose();
                    items.remove(row);
                  });
                },
              ),
            ),

          if (row.isReleased)
            const Padding(
              padding: EdgeInsets.only(bottom: 8.0),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Item Released (Locked)',
                  style: TextStyle(
                    color: Colors.orange,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),

          /// PRODUCT
          InkWell(
            onTap: row.isReleased
                ? null
                : () async {
                    final result = await _searchDialog(
                      label: loc?.product ?? 'Product',
                      items: products,
                    );

                    if (result != null) {
                      final v = result['id'] as int?;
                      row.productId = v;
                      row.supplierId = null;
                      row.batchId = null;

                      row.baseUnit = result['unit'] ?? 'PCS';
                      row.isSubUnitEnabled = result['is_sub_unit_enabled'] == 1;
                      row.subUnit = result['sub_unit']?.toString();
                      row.subUnitConversionRate =
                          (result['conversion_rate'] as num?)?.toDouble() ??
                          1.0;
                      row.sellInSubUnit = false;
                      row.saleUnit = row.baseUnit;

                      final isSale = txType == 'sale';
                      row.defaultBasePrice =
                          (isSale
                                  ? result['sale_price']
                                  : result['cost_price'] as num)
                              .toDouble();
                      final p = row.defaultBasePrice;
                      row.priceCtrl.text = p > 0
                          ? CurrencyFormatter.formatRaw(p)
                          : '';

                      // Default qty to 1 if not already set
                      if ((double.tryParse(row.qtyCtrl.text) ?? 0) <= 0) {
                        row.qtyCtrl.text = '1';
                      }

                      row.suppliers.clear();
                      row.batches.clear();

                      /// SALE → load suppliers
                      if (txType == 'sale' && v != null) {
                        final suppliers = List<Map<String, dynamic>>.from(
                          await StockBatchDao.getSuppliersByProduct(
                            productId: v,
                          ),
                        );
                        row.suppliers = suppliers;
                        if (suppliers.isEmpty) {
                          final batches = List<Map<String, dynamic>>.from(
                            await StockBatchDao.getAvailableBatches(
                              productId: v,
                            ),
                          );
                          row.batches = batches;
                          if (batches.isNotEmpty) {
                            row.batchId = batches.first['id'] as int;
                          }
                        }
                      }

                      setState(() {});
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
                          orElse: () => {
                            'name':
                                loc?.unknownProduct ??
                                loc?.unknownProduct ??
                                'Unknown Product',
                          },
                        );
                        final name = p['name'] ?? 'Unknown Product';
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
                          return '$name (${loc?.stock ?? 'Stock'}: $formattedStock)';
                        }
                        return name;
                      }(),
              ),
            ),
          ),

          /// =========================
          /// PRODUCT SALE & PURCHASE ATTRIBUTES (CUSTOM FIELDS / INVOICE ONLY)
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
                        const Text(
                          '(Invoice Only)',
                          style: TextStyle(fontSize: 10, color: Colors.grey),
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
                          children: const [
                            Icon(
                              Icons.dashboard_customize_outlined,
                              size: 15,
                              color: Color(0xFF0D9488),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Product Sale Attributes (Invoice Only)',
                              style: TextStyle(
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
                              children: [
                                const Icon(
                                  Icons.visibility_off_outlined,
                                  size: 12,
                                  color: Colors.blueGrey,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  loc?.hide ?? 'Hide',
                                  style: const TextStyle(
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

          const SizedBox(height: 12),

          /// SUPPLIER & BATCH (SALE ONLY - Hide if Reserved New Flow)
          if (!simpleSalesMode &&
              txType == 'sale' &&
              !(saleMode == 'RESERVED' && saleStatus != 'COMPLETED')) ...[
            if (row.suppliers.isNotEmpty) ...[
              AppDropdown<int>(
                value: row.suppliers.any((s) => s['id'] == row.supplierId)
                    ? row.supplierId
                    : null,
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
                    row.batches = List<Map<String, dynamic>>.from(
                      await StockBatchDao.getBatchesForSale(
                        productId: row.productId!,
                        supplierId: v,
                      ),
                    );
                    if (row.batches.isNotEmpty) {
                      row.batchId = row.batches.first['id'] as int;
                    }
                  }

                  setState(() {});
                },
              ),
              const SizedBox(height: 12),
            ],

            if (row.productId != null && row.batches.isNotEmpty)
              AppDropdown<int>(
                value: row.batches.any((b) => b['id'] == row.batchId)
                    ? row.batchId
                    : null,
                label: loc?.batchContainer ?? 'Batch / Container',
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
          ],

          /// =========================
          /// SELLING UNIT (BASE vs SUB-UNIT)
          /// =========================
          if (row.productId != null && row.isSubUnitEnabled) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<bool>(
              decoration: InputDecoration(
                labelText: loc?.sellingUnit ?? 'Selling Unit',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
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
              onChanged: row.isReleased
                  ? null
                  : (v) {
                      if (v != null && v != row.sellInSubUnit) {
                        setState(() {
                          row.sellInSubUnit = v;
                          row.saleUnit = v ? (row.subUnit ?? '') : row.baseUnit;

                          final baseRate = row.defaultBasePrice > 0
                              ? row.defaultBasePrice
                              : (double.tryParse(row.priceCtrl.text) ?? 0.0);
                          if (v) {
                            if (row.subUnitConversionRate > 0) {
                              row.priceCtrl.text = CurrencyFormatter.formatRaw(
                                baseRate / row.subUnitConversionRate,
                              );
                            }
                          } else {
                            row.priceCtrl.text = CurrencyFormatter.formatRaw(
                              baseRate,
                            );
                          }
                        });
                      }
                    },
            ),
          ],

          const SizedBox(height: 12),

          /// =========================
          /// GARDER CONVERSION (IRON)
          /// =========================
          if (txType == 'sale' && kAllowUnitConversion) ...[
            SwitchListTile(
              title: Text(
                loc?.useUnitConversionCalculator ??
                    'Use Unit Conversion / Calculator',
              ),
              value: row.useConversion,
              onChanged: row.isReleased
                  ? null
                  : (v) => setState(() => row.useConversion = v),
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
                      onChanged: row.isReleased
                          ? null
                          : (v) => setState(() {
                              row.isIronMode = true;
                              row.isTRMode = false;
                            }),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<int>(
                      title: const Text(
                        'TR/Plastic',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: 1,
                      // ignore: deprecated_member_use
                      groupValue: row.isIronMode ? 0 : (row.isTRMode ? 1 : -1),
                      // ignore: deprecated_member_use
                      onChanged: row.isReleased
                          ? null
                          : (v) => setState(() {
                              row.isIronMode = false;
                              row.isTRMode = true;
                            }),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              if (row.isIronMode || row.isTRMode) ...[
                LayoutBuilder(
                  builder: (context, c) {
                    Widget buildLenField() => TextFormField(
                      initialValue: row.garderLength.toString(),
                      decoration: InputDecoration(
                        labelText: loc?.lengthFeet ?? 'Length (Feet)',
                      ),
                      enabled: !row.isReleased,
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        row.garderLength = double.tryParse(v) ?? 1.0;
                        if (row.isTRMode) {
                          row.qtyCtrl.text = (row.garderLength * row.garderRate)
                              .toStringAsFixed(2);
                        }
                        setState(() {});
                      },
                    );

                    Widget buildRateField() => TextFormField(
                      initialValue: row.garderRate.toStringAsFixed(
                        row.garderRate.truncateToDouble() == row.garderRate
                            ? 0
                            : 3,
                      ),
                      decoration: InputDecoration(
                        labelText: loc?.weightFtKg ?? 'Weight/Ft (KG)',
                      ),
                      enabled: !row.isReleased,
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        row.garderRate = double.tryParse(v) ?? 1.0;
                        if (row.isTRMode) {
                          row.qtyCtrl.text = (row.garderLength * row.garderRate)
                              .toStringAsFixed(2);
                        }
                        setState(() {});
                      },
                    );

                    if (c.maxWidth < 400) {
                      return Column(
                        children: [
                          buildLenField(),
                          const SizedBox(height: 12),
                          buildRateField(),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: buildLenField()),
                        const SizedBox(width: 8),
                        Expanded(child: buildRateField()),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    if (row.isIronMode) {
                      final pieces = double.tryParse(row.qtyCtrl.text) ?? 0;
                      final pricePerPiece =
                          double.tryParse(row.priceCtrl.text) ?? 0;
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
                      final pricePerKg =
                          double.tryParse(row.priceCtrl.text) ?? 0;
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
                const SizedBox(height: 12),
              ] else ...[
                LayoutBuilder(
                  builder: (context, c) {
                    if (c.maxWidth < 450) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: row.baseUnit,
                                  enabled: false,
                                  decoration: InputDecoration(
                                    labelText: loc?.baseUnit ?? 'Base Unit',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  initialValue: row.saleUnit,
                                  decoration: InputDecoration(
                                    labelText: loc?.saleUnit ?? 'Sale Unit',
                                  ),
                                  onChanged: (v) => row.saleUnit = v,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<bool>(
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
                                setState(() => row.conversionMultiply = v);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: row.conversionFactor.toString(),
                            decoration: InputDecoration(
                              labelText:
                                  loc?.conversionFactor ?? 'Conversion Factor',
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) =>
                                row.conversionFactor = double.tryParse(v) ?? 1,
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Row(
                          children: [
                            if (row.isSubUnitEnabled)
                              Expanded(
                                child: DropdownButtonFormField<bool>(
                                  decoration: InputDecoration(
                                    labelText: loc?.unit ?? 'Unit',
                                  ),
                                  value: row.sellInSubUnit,
                                  items: [
                                    DropdownMenuItem(
                                      value: false,
                                      child: Text(row.baseUnit),
                                    ),
                                    if (row.subUnit != null &&
                                        row.subUnit!.isNotEmpty)
                                      DropdownMenuItem(
                                        value: true,
                                        child: Text(row.subUnit!),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null && v != row.sellInSubUnit) {
                                      setState(() {
                                        row.sellInSubUnit = v;
                                        row.saleUnit = v
                                            ? (row.subUnit ?? '')
                                            : row.baseUnit;

                                        if (v) {
                                          row.priceCtrl.text =
                                              CurrencyFormatter.formatRaw(
                                                row.defaultBasePrice /
                                                    row.subUnitConversionRate,
                                              );
                                        } else {
                                          row.priceCtrl.text =
                                              CurrencyFormatter.formatRaw(
                                                row.defaultBasePrice,
                                              );
                                        }
                                      });
                                    }
                                  },
                                ),
                              )
                            else ...[
                              Expanded(
                                child: TextFormField(
                                  initialValue: row.baseUnit,
                                  enabled: false,
                                  decoration: InputDecoration(
                                    labelText: loc?.baseUnit ?? 'Base Unit',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  initialValue: row.saleUnit,
                                  decoration: InputDecoration(
                                    labelText: loc?.saleUnit ?? 'Sale Unit',
                                  ),
                                  onChanged: (v) => row.saleUnit = v,
                                ),
                              ),
                            ],
                          ],
                        ),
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
                                    child: Text(
                                      loc?.multiply ?? 'Multiply (×)',
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: false,
                                    child: Text(loc?.divide ?? 'Divide (÷)'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => row.conversionMultiply = v);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                initialValue: row.conversionFactor.toString(),
                                decoration: InputDecoration(
                                  labelText:
                                      loc?.conversionFactor ??
                                      'Conversion Factor',
                                ),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => row.conversionFactor =
                                    double.tryParse(v) ?? 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
            ],
          ],

          /// QTY + PRICE
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: row.qtyCtrl,
                  enabled: !row.isReleased,
                  label:
                      'Quantity ${row.productId != null ? "($activeUnit)" : ""}',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: row.priceCtrl,
                  enabled: !row.isReleased,
                  label:
                      'Price ${row.productId != null ? "per $activeUnit" : ""}',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          if (txType == 'sale' && row.productId != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: row.isReleased
                  ? null
                  : () {
                      setState(() {
                        row.useCustomCostRate = !row.useCustomCostRate;
                        if (row.useCustomCostRate &&
                            row.costRateCtrl.text.isEmpty &&
                            row.defaultBasePrice > 0) {
                          row.costRateCtrl.text = CurrencyFormatter.formatRaw(
                            row.defaultBasePrice,
                          );
                          row.customCostRate = row.defaultBasePrice;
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
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: row.isReleased
                            ? null
                            : (v) {
                                setState(() {
                                  row.useCustomCostRate = v ?? false;
                                  if (row.useCustomCostRate &&
                                      row.costRateCtrl.text.isEmpty &&
                                      row.defaultBasePrice > 0) {
                                    row.costRateCtrl.text =
                                        CurrencyFormatter.formatRaw(
                                          row.defaultBasePrice,
                                        );
                                    row.customCostRate = row.defaultBasePrice;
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
                controller: row.costRateCtrl,
                enabled: !row.isReleased,
                label: 'Custom Buy / Cost Price',
                hintText: row.defaultBasePrice > 0
                    ? 'Default: ${CurrencyFormatter.formatRaw(row.defaultBasePrice)}'
                    : 'Enter buy price',
                helperText:
                    'Profit will be calculated from this buy price instead of purchase rate',
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
