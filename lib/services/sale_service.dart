// import 'package:inventory_management_system/data/daos/transaction_dao.dart';
//
// class SaleService {
//   static Future<void> sell({
//     required int businessId,
//     required int productId,
//     required double quantity,
//     required double unitPrice,
//     int? customerId,
//     bool isCash = true,
//   }) async {
//     final total = quantity * unitPrice;
//
//     // 1️⃣ Create master transaction
//     final txId = await TransactionDao.createTransaction(
//       businessId: businessId,
//       partyId: customerId,
//       type: 'sale',
//       total: total,
//     );
//
//     // 2️⃣ Add transaction item
//     await TransactionDao.addItem(
//       transactionId: txId,
//       productId: productId,
//       quantity: quantity,
//       price: unitPrice,
//     );
//
//     // 3️⃣ Stock OUT
//     // await TransactionDao.stockMove(
//     //   transactionId: txId,
//     //   productId: productId,
//     //   type: 'out',
//     //   quantity: quantity,
//     // );
//
//     // 4️⃣ Cash IN (cash sale)
//     if (isCash) {
//       // await TransactionDao.cashEntry(
//         transactionId: txId,
//         type: 'in',
//         amount: total,
//       );
//     }
//
//     // 5️⃣ Customer balance increase (credit sale)
//     if (customerId != null && !isCash) {
//       await TransactionDao.updatePartyBalance(
//         partyId: customerId,
//         amount: total,
//         increase: true,
//       );
//     }
//   }
// }
