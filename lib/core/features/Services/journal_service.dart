import '../../../database/database_helper.dart';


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
    required int businessId,
    required String description,
    required String source,
    required int sourceId,
    required List<JournalLine> lines,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final entryId = await txn.insert('journal_entries', {
        'business_id': businessId,
        'date': DateTime.now().toIso8601String(),
        'description': description,
        'source': source,
        'source_id': sourceId,
        'created_at': DateTime.now().toIso8601String(),
      });

      double totalDebit = 0;
      double totalCredit = 0;

      for (final line in lines) {
        totalDebit += line.debit;
        totalCredit += line.credit;

        await txn.insert('journal_lines', {
          'journal_entry_id': entryId,
          'account_id': line.accountId,
          'debit': line.debit,
          'credit': line.credit,
        });
      }

      if (totalDebit != totalCredit) {
        throw Exception(
          'Journal not balanced: DR=$totalDebit CR=$totalCredit',
        );
      }
    });
  }
}
