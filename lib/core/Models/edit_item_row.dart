import 'package:flutter/material.dart';
class EditItemRow {
  final int? itemId;
  int? productId;
  int? batchId;

  double saleQty;
  double baseQty;
  double price;

  String saleUnit;
  String baseUnit;

  // 🔥 CONTROLLERS
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;

  EditItemRow({
    required this.itemId,
    this.productId,
    this.batchId,
    required this.saleQty,
    required this.baseQty,
    required this.price,
    required this.saleUnit,
    required this.baseUnit,
  })  : qtyCtrl = TextEditingController(
    text: saleQty.toStringAsFixed(2),
  ),
        priceCtrl = TextEditingController(
          text: price.toStringAsFixed(2),
        );

  double get total => saleQty * price;

  void dispose() {
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}
