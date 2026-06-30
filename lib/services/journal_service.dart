import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class JournalLine {
  final int accountId;
  final double debit;
  final double credit;

  const JournalLine({required this.accountId, this.debit = 0, this.credit = 0});
}

class JournalService {
  static Future<void> post({
    DatabaseExecutor? db,
    required int businessId,
    required String description,
    required String source,
    required int sourceId,
    required List<JournalLine> lines,
  }) async {
    Future<void> action(DatabaseExecutor txn) async {
      double totalDebit = 0;
      double totalCredit = 0;

      for (final line in lines) {
        totalDebit += line.debit;
        totalCredit += line.credit;
      }

      // Use a small epsilon for floating point comparison (e.g., 0.0001)
      if ((totalDebit - totalCredit).abs() > 0.0001) {
        throw Exception(
          'Journal not balanced: DR=${totalDebit.toStringAsFixed(4)} CR=${totalCredit.toStringAsFixed(4)}',
        );
      }

      final entryId = await DatabaseHelper.instance
          .insertSync('journal_entries', {
            'business_id': businessId,
            'date': DateTime.now().toIso8601String(),
            'description': description,
            'source': source,
            'source_id': sourceId,
            'created_at': DateTime.now().toIso8601String(),
          }, executor: txn);

      for (final line in lines) {
        await DatabaseHelper.instance.insertSync('journal_lines', {
          'journal_entry_id': entryId,
          'account_id': line.accountId,
          'debit': line.debit,
          'credit': line.credit,
        }, executor: txn);
      }
    }

    // 🔥 CASE 1: Already inside transaction
    if (db != null) {
      await action(db);
      return;
    }

    // 🔥 CASE 2: Standalone call
    final database = await DatabaseHelper.instance.database;

    await database.transaction((txn) async {
      await action(txn);
    });
  }
}
