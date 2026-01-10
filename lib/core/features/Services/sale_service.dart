// import '../../../database/transaction_dao.dart';
//
//
// class SaleService {
//   static Future<void> createSale({
//     required int businessId,
//     required int customerId,
//     required int productId,
//     required double quantity,
//     required double unitPrice,
//     required bool isCash,
//   }) async {
//     final total = quantity * unitPrice;
//
//     // 1️⃣ Create transaction
//     final txId = await TransactionDao.createTransaction(
//       businessId: businessId,
//       partyId: customerId,
//       type: 'sale',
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
//     // 3️⃣ Stock OUT
//     // await TransactionDao.stockMove(
//     //   transactionId: txId,
//     //   productId: productId,
//     //   type: 'out',
//     //   quantity: quantity,
//     // );
//
//     // 4️⃣ Cash IN (only if cash sale)
//     if (isCash) {
//       await TransactionDao.cashEntry(
//         transactionId: txId,
//         type: 'in',
//         amount: total,
//       );
//     }
//
//     // 5️⃣ Customer balance increases (udhaar)
//     await TransactionDao.updatePartyBalance(
//       partyId: customerId,
//       amount: total,
//       increase: true,
//     );
//   }
// }
