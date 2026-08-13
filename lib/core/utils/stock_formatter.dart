class StockFormatter {
  static String format(
    double stock,
    String baseUnit, {
    bool isSubUnitEnabled = false,
    String? subUnit,
    double conversionRate = 1.0,
  }) {
    if (!isSubUnitEnabled || subUnit == null || subUnit.isEmpty || conversionRate <= 0) {
      // Show integer without .0 if possible, or up to 2 decimal places
      final formattedStock = stock == stock.toInt() ? stock.toInt().toString() : stock.toStringAsFixed(2);
      return "$formattedStock $baseUnit";
    }

    final totalSubUnits = (stock * conversionRate).round();
    final convInt = conversionRate.toInt();
    
    // Safety check for integer division by zero
    if (convInt <= 0) {
       final formattedStock = stock == stock.toInt() ? stock.toInt().toString() : stock.toStringAsFixed(2);
       return "$formattedStock $baseUnit";
    }

    final baseCount = totalSubUnits ~/ convInt;
    final subCount = totalSubUnits % convInt;

    if (baseCount == 0 && subCount == 0) {
      return "0 $baseUnit";
    } else if (baseCount == 0) {
      return "$subCount $subUnit";
    } else if (subCount == 0) {
      return "$baseCount $baseUnit";
    } else {
      return "$baseCount $baseUnit, $subCount $subUnit";
    }
  }
}
