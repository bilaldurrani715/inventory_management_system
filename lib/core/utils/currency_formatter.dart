import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final NumberFormat _fmt2 = NumberFormat('#,##0.00', 'en_US');
  static final NumberFormat _fmtInt = NumberFormat('#,##0', 'en_US');

  /// Formats amount into a currency string with commas.
  /// If there is no fractional value (e.g. 45.00), it shows as "45".
  /// If there are decimals (e.g. 45.50 or 45.75), it shows the decimals.
  /// - `45.0` -> `"45"`
  /// - `1250.0` -> `"1,250"`
  /// - `1250.5` -> `"1,250.50"`
  /// - `1250.75` -> `"1,250.75"`
  /// - `1250.755` -> `"1,250.755"`
  static String format(
    num? amount, {
    bool showSymbol = false,
    String symbol = 'Rs ',
    bool forceDecimals = false,
  }) {
    if (amount == null) return showSymbol ? '${symbol}0' : '0';
    final double val = amount.toDouble();
    String formatted;

    final bool isInteger = (val - val.roundToDouble()).abs() < 0.00001;

    if (isInteger && !forceDecimals) {
      formatted = _fmtInt.format(val);
    } else {
      // Check if value has more than 2 decimal places
      final fixed4 = val.toStringAsFixed(4);
      final trimmed = fixed4.replaceAll(RegExp(r'0*$'), '');
      if (trimmed.contains('.') && trimmed.split('.')[1].length > 2) {
        final parts = trimmed.split('.');
        final intPart = _fmtInt.format(double.parse(parts[0]));
        formatted = '$intPart.${parts[1]}';
      } else {
        formatted = _fmt2.format(val);
      }
    }

    return showSymbol ? '$symbol$formatted' : formatted;
  }

  /// Formats amount for raw text input fields (without commas), preserving exact decimals.
  /// - `150.0` -> `"150"`
  /// - `150.5` -> `"150.5"`
  /// - `150.75` -> `"150.75"`
  static String formatRaw(num? amount) {
    if (amount == null) return '';
    final double val = amount.toDouble();
    if ((val - val.roundToDouble()).abs() < 0.00001) {
      return val.toInt().toString();
    }
    return val
        .toStringAsFixed(4)
        .replaceAll(RegExp(r'0*$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }
}
