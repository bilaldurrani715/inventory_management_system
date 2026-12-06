import 'package:flutter_test/flutter_test.dart';
import 'package:inventory_management_system/core/utils/urdu_reshaper.dart';

void main() {
  test('UrduReshaper tests', () {
    final s1 = UrduReshaper.reshape('رضا');
    final s2 = UrduReshaper.reshape('چائے');
    final s3 = UrduReshaper.reshape('تھوک');
    print('Original: رضا -> Reshaped: $s1 (hex: ${s1.runes.map((r) => r.toRadixString(16)).toList()})');
    print('Original: چائے -> Reshaped: $s2 (hex: ${s2.runes.map((r) => r.toRadixString(16)).toList()})');
    print('Original: تھوک -> Reshaped: $s3 (hex: ${s3.runes.map((r) => r.toRadixString(16)).toList()})');

    expect(s1.isNotEmpty, true);
    expect(s2.isNotEmpty, true);
    expect(s3.isNotEmpty, true);
  });
}
