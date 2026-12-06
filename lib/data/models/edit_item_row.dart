import 'package:flutter/material.dart';

class EditItemRow {
  int? itemId;

  int? productId;

  int? supplierId;

  int? batchId;

  int? investorId;

  /// UI DATA
  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];
  List<Map<String, dynamic>> investors = [];

  bool isSubUnitEnabled = false;
  String? subUnit;
  double subUnitConversionRate = 1.0;
  bool sellInSubUnit = false;
  double defaultBasePrice = 0;

  /// UNITS
  String saleUnit;
  String baseUnit;
  bool useConversion;
  bool isIronMode;
  bool isTRMode;
  double conversionFactor;
  bool conversionMultiply;
  double garderLength;
  double garderRate;
  
  String discountType;
  double discountValue;

  /// PRODUCT SALE ATTRIBUTES (CUSTOM FIELDS & SERIAL/IMEI)
  Map<String, String> customFieldValues = {};
  final Map<String, TextEditingController> customFieldControllers = {};
  bool showExtraDetails = false;
  String? serialNo;

  /// CONTROLLERS
  late TextEditingController qtyCtrl;
  late TextEditingController priceCtrl;
  late TextEditingController discountCtrl;
  late TextEditingController costRateCtrl;
  double? customCostRate;
  bool useCustomCostRate;

  bool isReleased;

  EditItemRow({
    required this.itemId,
    required this.productId,
    required this.batchId,
    required double saleQty,
    required double baseQty,
    required double price,
    this.customCostRate,
    this.useCustomCostRate = false,
    required this.saleUnit,
    required this.baseUnit,
    this.useConversion = false,
    this.isIronMode = false,
    this.isTRMode = false,
    this.conversionFactor = 1.0,
    this.conversionMultiply = true,
    this.garderLength = 1.0,
    this.garderRate = 1.0,
    this.isReleased = false,
    this.discountType = 'percent',
    this.discountValue = 0.0,
    Map<String, String>? initialCustomFields,
    this.serialNo,
  }) {
    if (customCostRate != null && customCostRate! > 0) {
      useCustomCostRate = true;
    }
    qtyCtrl = TextEditingController(text: saleQty.toString());
    priceCtrl = TextEditingController(text: price.toString());
    costRateCtrl = TextEditingController(
      text: (customCostRate != null && customCostRate! > 0)
          ? customCostRate.toString()
          : '',
    );
    discountCtrl = TextEditingController(text: discountValue > 0 ? discountValue.toString() : '');
    if (initialCustomFields != null && initialCustomFields.isNotEmpty) {
      customFieldValues = Map<String, String>.from(initialCustomFields);
      showExtraDetails = true;
    }
  }

  double get qty => double.tryParse(qtyCtrl.text) ?? 0;

  double get unitPrice => double.tryParse(priceCtrl.text) ?? 0;

  double get total {
    final t = qty * unitPrice;
    final dValue = double.tryParse(discountCtrl.text) ?? 0;
    if (discountType == 'amount') {
      return t - dValue;
    } else {
      return t * (1 - (dValue / 100));
    }
  }

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
    costRateCtrl.dispose();
    discountCtrl.dispose();
    for (final c in customFieldControllers.values) {
      c.dispose();
    }
  }
}
