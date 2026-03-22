// import 'package:inventory_management_system/data/daos/transaction_dao.dart';
//
// class PurchaseService {
//   static Future<void> purchase({
//     required int businessId,
//     required int productId,
//     required double quantity,
//     required double unitPrice,
//     int? supplierId,
//     bool paid = true,
//   }) async {
//     final total = quantity * unitPrice;
//
//     // 1️⃣ Create master transaction
//     final txId = await TransactionDao.createTransaction(
//       businessId: businessId,
//       partyId: supplierId,
//       type: 'purchase',
//       total: total,
//     );
//
//     // 2️⃣ Add item
//     await TransactionDao.addItem(
//       transactionId: txId,
//       productId: productId,
//       quantity: quantity,
//       price: unitPrice,
//     );
//
//     // 3️⃣ Stock IN
//     // await TransactionDao.stockMove(
//     //   transactionId: txId,
//     //   productId: productId,
//     //   type: 'in',
//     //   quantity: quantity,
//     // );
//
//     // 4️⃣ Cash OUT (if paid)
//     if (paid) {
//       await TransactionDao.cashEntry(
//         transactionId: txId,
//         type: 'out',
//         amount: total,
//       );
//     }
//
//     // 5️⃣ Supplier balance increase (credit purchase)
//     if (supplierId != null && !paid) {
//       await TransactionDao.updatePartyBalance(
//         partyId: supplierId,
//         amount: total,
//         increase: true,
//       );
//     }
//   }
// }
