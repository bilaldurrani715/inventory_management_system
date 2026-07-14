// import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
//
// class ReportsDetailDialog extends StatefulWidget {
//   final int productId;
//   final String productName;
//
//   const ReportsDetailDialog({
//     super.key,
//     required this.productId,
//     required this.productName,
//   });
//
//   @override
//   State<ReportsDetailDialog> createState() => _ReportsDetailDialogState();
// }
//
// class _ReportsDetailDialogState extends State<ReportsDetailDialog> {
//   List<Map<String, dynamic>> variants = [];
//   bool loading = true;
//
//   @override
//   void initState() {
//     super.initState();
//     _load();
//   }
//
//   Future<void> _load() async {
//     // variants = await ReportDao.variantsInStock(widget.productId);
//     setState(() => loading = false);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Dialog(
//       insetPadding: const EdgeInsets.all(40),
//       child: Container(
//         padding: const EdgeInsets.all(24),
//         width: 800,
//         child: loading
//             ? const Center(child: CircularProgressIndicator())
//             : Column(
//           mainAxisSize: MainAxisSize.min, // 🔴 IMPORTANT
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text(
//               widget.productName,
//               style: const TextStyle(
//                   fontSize: 22, fontWeight: FontWeight.bold),
//             ),
//             const SizedBox(height: 16),
//             SizedBox(
//                 height: 250,
//                 child: _table()),
//             Align(
//               alignment: Alignment.centerRight,
//               child: TextButton(
//                 onPressed: () => Navigator.pop(context),
//                 child: Text(AppLocalizations.of(context)?.close ?? 'Close'),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _table() {
//     if (variants.isEmpty) {
//       return const Center(child: Text(AppLocalizations.of(context)?.noStockAvailable ?? 'No stock available'));
//     }
//
//     return SingleChildScrollView(
//       child: DataTable(
//         columns: const [
//           DataColumn(label: Text(AppLocalizations.of(context)?.variant ?? 'Variant')),
//           DataColumn(label: Text(AppLocalizations.of(context)?.stock ?? 'Stock')),
//         ],
//         rows: variants.map((v) {
//           return DataRow(cells: [
//             DataCell(Text(_variantLabel(v))),
//             DataCell(Text(
//               v['stock'].toString(),
//               style: const TextStyle(
//                 color: Colors.green,
//                 fontWeight: FontWeight.bold,
//               ),
//             )),
//           ]);
//         }).toList(),
//       ),
//     );
//   }
//
//   String _variantLabel(Map<String, dynamic> v) {
//     final parts = <String>[];
//     if (v['size'] != null) parts.add(v['size']);
//     if (v['length'] != null) parts.add('${v['length']}ft');
//     if (v['gauge'] != null) parts.add('G${v['gauge']}');
//     if (v['color'] != null) parts.add(v['color']);
//     if (v['brand'] != null) parts.add(v['brand']);
//     if (v['shape'] != null) parts.add(v['shape']);
//     if (v['type'] != null) parts.add(v['type']);
//     if (v['grade'] != null) parts.add(v['grade']);
//     return parts.join(' | ');
//   }
// }
