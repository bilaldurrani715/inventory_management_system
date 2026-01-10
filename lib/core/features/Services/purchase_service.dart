// import '../../../database/transaction_dao.dart';
//
//
// class PurchaseService {
//   static Future<void> createPurchase({
//     required int businessId,
//     required int supplierId,
//     required int productId,
//     required double quantity,
//     required double unitCost,
//     required bool isCash,
//   }) async {
//     final total = quantity * unitCost;
//
//     // 1️⃣ Create transaction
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
//       price: unitCost,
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
//     if (isCash) {
//       await TransactionDao.cashEntry(
//         transactionId: txId,
//         type: 'out',
//         amount: total,
//       );
//     }
//
//     // 5️⃣ Supplier balance increases
//     await TransactionDao.updatePartyBalance(
//       partyId: supplierId,
//       amount: total,
//       increase: true,
//     );
//   }
// }
