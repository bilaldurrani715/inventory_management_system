import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class JournalLine {
  final int accountId;
  final double debit;
  final double credit;

  const JournalLine({
    required this.accountId,
    this.debit = 0,
    this.credit = 0,
  });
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

      if (totalDebit != totalCredit) {
        throw Exception(
          'Journal not balanced: DR=$totalDebit CR=$totalCredit',
        );
      }

      final entryId = await txn.insert('journal_entries', {
        'business_id': businessId,
        'date': DateTime.now().toIso8601String(),
        'description': description,
        'source': source,
        'source_id': sourceId,
        'created_at': DateTime.now().toIso8601String(),
      });

      for (final line in lines) {
        await txn.insert('journal_lines', {
          'journal_entry_id': entryId,
          'account_id': line.accountId,
          'debit': line.debit,
          'credit': line.credit,
        });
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
