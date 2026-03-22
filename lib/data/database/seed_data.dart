// import 'package:inventory_management_system/data/database/database_helper.dart';
//
// class SeedData {
//   static Future<void> seedAll() async {
//     final db = await DatabaseHelper.instance.database;
//
//     /// 🔐 Prevent reseeding
//     final check = await db.query('products', limit: 1);
//     if (check.isNotEmpty) return;
//
//     /// ================================
//     /// PRODUCTS
//     /// ================================
//     final garderId = await _product(
//       db,
//       'Garder',
//       'Iron',
//       'feet',
//       length: true,
//       gauge: true,
//     );
//
//     final tIronId = await _product(
//       db,
//       'T-Iron',
//       'Iron',
//       'pcs',
//       size: true,
//     );
//
//     final saryaId = await _product(
//       db,
//       'Sarya',
//       'Iron',
//       'kg',
//       size: true,
//       type: true,
//     );
//
//     final wireId = await _product(
//       db,
//       'Building Wire',
//       'Wire',
//       'kg',
//     );
//
//     final ringsId = await _product(
//       db,
//       'Rings',
//       'Iron',
//       'pcs',
//       shape: true,
//       size: true,
//     );
//
//     final paintId = await _product(
//       db,
//       'Paint',
//       'Paint',
//       'ltr',
//       size: true,
//       color: true,
//     );
//
//     final plasticId = await _product(
//       db,
//       'Plastic',
//       'Plastic',
//       'roll',
//       size: true,
//       length: true,
//     );
//
//     final cementId = await _product(
//       db,
//       'Cement',
//       'Cement',
//       'bag',
//       brand: true,
//     );
//
//     final powderId = await _product(
//       db,
//       'Powder',
//       'Powder',
//       'bag',
//     );
//
//     final chipsId = await _product(
//       db,
//       'Chips',
//       'Chips',
//       'kg',
//       color: true,
//     );
//
//     final bricksId = await _product(
//       db,
//       'Bricks',
//       'Bricks',
//       'pcs',
//       shape: true,
//       brand: true,
//     );
//
//     /// ================================
//     /// VARIANTS
//     /// ================================
//
//     /// 🔹 Garder
//     final garderLengths = [10,11,12,13,14,15,16,17,18,19,20];
//     final garderGauges = [2.5, 3.0, 3.5, 4.0];
//     for (final l in garderLengths) {
//       for (final g in garderGauges) {
//         await _variant(
//           db,
//           garderId,
//           length: l.toDouble(),
//           gauge: g,
//         );
//       }
//     }
//
//     /// 🔹 T-Iron
//     for (final s in ['1000x1000', '1100x1100', '1200x1200']) {
//       await _variant(db, tIronId, size: s);
//     }
//
//     /// 🔹 Sarya
//     final sutars = ['0.5', '5', '6'];
//     final grades = ['Commercial', 'Special', '60 Grade'];
//     for (final s in sutars) {
//       for (final g in grades) {
//         await _variant(
//           db,
//           saryaId,
//           size: '$s Sutar',
//           type: g,
//         );
//       }
//     }
//     await _variant(db, saryaId, size: 'Pin');
//
//     /// 🔹 Building Wire (single variant)
//     await _variant(db, wireId);
//
//     /// 🔹 Rings
//     final ringData = {
//       'Square': ['7x7','6x6','7x9','7x4','7x5'],
//       'Triangle': ['7x7','6x6','7x4','7x5'],
//     };
//     for (final entry in ringData.entries) {
//       for (final s in entry.value) {
//         await _variant(
//           db,
//           ringsId,
//           shape: entry.key,
//           size: s,
//         );
//       }
//     }
//
//     /// 🔹 Paint
//     final paintSizes = ['Quarter', 'Gallon'];
//     final colors = ['Red', 'Blue', 'Green', 'Purple'];
//     for (final s in paintSizes) {
//       for (final c in colors) {
//         await _variant(
//           db,
//           paintId,
//           size: s,
//           color: c,
//         );
//       }
//     }
//
//     /// 🔹 Plastic
//     for (final w in [10, 12, 14, 16, 18, 20]) {
//       await _variant(
//         db,
//         plasticId,
//         size: '$w ft',
//       );
//     }
//
//     /// 🔹 Cement
//     for (final b in ['Kohat', 'Lucky', 'Cherat', 'Bestway', 'Flying Pakistan']) {
//       await _variant(
//         db,
//         cementId,
//         brand: b,
//       );
//     }
//
//     /// 🔹 Chips
//     for (final c in colors) {
//       await _variant(
//         db,
//         chipsId,
//         color: c,
//       );
//     }
//
//     /// 🔹 Bricks
//     final brickTypes = ['Goatka', 'Tail', 'Inchi'];
//     final brickBrands = ['Bannu', 'Lucky', 'Yarak'];
//     for (final t in brickTypes) {
//       for (final b in brickBrands) {
//         await _variant(
//           db,
//           bricksId,
//           shape: t,
//           brand: b,
//         );
//       }
//     }
//   }
//
//   /// ================================
//   /// HELPERS
//   /// ================================
//
//   static Future<int> _product(
//       db,
//       String name,
//       String category,
//       String unit, {
//         bool brand = false,
//         bool size = false,
//         bool length = false,
//         bool color = false,
//         bool type = false,
//         bool gauge = false,
//         bool shape = false,
//       }) async {
//     return await db.insert('products', {
//       'name': name,
//       'category': category,
//       'unit': unit,
//       'useBrand': brand ? 1 : 0,
//       'useSize': size ? 1 : 0,
//       'useLength': length ? 1 : 0,
//       'useColor': color ? 1 : 0,
//       'useType': type ? 1 : 0,
//       'useGauge': gauge ? 1 : 0,
//       'useShape': shape ? 1 : 0,
//     });
//   }
//
//   static Future<void> _variant(
//       db,
//       int productId, {
//         String? brand,
//         String? size,
//         double? length,
//         String? color,
//         String? type,
//         double? gauge,
//         String? shape,
//       }) async {
//     await db.insert('product_variants', {
//       'productId': productId,
//       'brand': brand,
//       'size': size,
//       'length': length,
//       'color': color,
//       'type': type,
//       'gauge': gauge,
//       'shape': shape,
//     });
//   }
// }
