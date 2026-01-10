import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

class RecentTransactionsTable extends StatelessWidget {
  const RecentTransactionsTable({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Transaction ID')),
          DataColumn(label: Text('Item Name')),
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('Quantity')),
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          _row('#TRX-0912', 'Steel Rebar 12mm', 'Stock Out', '500 kg', 'Oct 24', 'Completed'),
          _row('#TRX-0911', 'Cement Bags (50kg)', 'Stock In', '200 Bags', 'Oct 24', 'Completed'),
          _row('#TRX-0910', 'Iron Sheet 2mm', 'Stock Out', '12 Sheets', 'Oct 23', 'Completed'),
          _row('#TRX-0909', 'Binding Wire', 'Stock Out', '50 kg', 'Oct 23', 'Pending'),
        ],
      ),
    );
  }

  static DataRow _row(String id, String item, String type, String qty, String date, String status) {
    return DataRow(cells: [
      DataCell(Text(id)),
      DataCell(Text(item)),
      DataCell(Text(type)),
      DataCell(Text(qty)),
      DataCell(Text(date)),
      DataCell(Text(status)),
    ]);
  }
}
