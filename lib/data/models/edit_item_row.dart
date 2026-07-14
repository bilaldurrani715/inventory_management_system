import 'package:flutter/material.dart';

class EditItemRow {
  int? itemId;

  int? productId;

  int? supplierId;

  int? batchId;

  /// UI DATA
  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];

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

  /// CONTROLLERS
  late TextEditingController qtyCtrl;
  late TextEditingController priceCtrl;

  bool isReleased;

  EditItemRow({
    required this.itemId,
    required this.productId,
    required this.batchId,
    required double saleQty,
    required double baseQty,
    required double price,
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
  }) {
    qtyCtrl = TextEditingController(text: saleQty.toString());
    priceCtrl = TextEditingController(text: price.toString());
  }

  double get qty => double.tryParse(qtyCtrl.text) ?? 0;

  double get unitPrice => double.tryParse(priceCtrl.text) ?? 0;

  double get total => qty * unitPrice;

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}
