import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

// We will copy the EXACT implementation of fetchDailyRecoveries here to see what it outputs.
void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final startDate = DateTime.parse('2026-08-25');
  final endDate = DateTime.parse('2026-08-25');
  
  final startStr = startDate.toIso8601String().split('T')[0];
  final endStr = endDate.toIso8601String().split('T')[0];
  
  final parties = await db.rawQuery('''
    SELECT DISTINCT p.id as party_id, p.name as party_name, p.type as party_type
    FROM cash_entries ce
    JOIN transactions t ON ce.transaction_id = t.id
    JOIN parties p ON t.party_id = p.id
    WHERE ce.type = 'in' 
      AND p.type = 'customer'
      AND ce.is_deleted = 0
      AND t.is_deleted = 0
      AND substr(ce.created_at, 1, 10) >= ?
      AND substr(ce.created_at, 1, 10) <= ?
  ''', [startStr, endStr]);

  print('Parties returned: ' + parties.length.toString());

  List<Map<String, dynamic>> dailyRecoveries = [];

  for (var p in parties) {
    int partyId = p['party_id'] as int;
    String partyType = p['party_type'] as String;
    String partyName = p['party_name'] as String;

    final tx = await db.rawQuery('''
      SELECT t.id, t.bill_no, t.type, t.total, t.is_return, t.salesman,
      COALESCE(t.transaction_date, t.created_at) as created_at, 'transaction' as entry_type
      FROM transactions t
      WHERE t.party_id = ? AND t.type IN ('sale','purchase') AND t.is_deleted = 0
    ''', [partyId]);
    
    final cash = await db.rawQuery('''
      SELECT ce.transaction_id as id, t.bill_no, ce.type, ce.amount as total,
      COALESCE(pd.payment_date, ce.created_at) as payment_date,
      ce.created_at as actual_created_at, pd.payment_type, pd.bank_name, pd.account, pd.transaction_ref,
      'cash' as entry_type
      FROM cash_entries ce
      LEFT JOIN transactions t ON t.id = ce.transaction_id
      LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
      WHERE t.party_id = ? AND ce.is_deleted = 0 AND t.is_deleted = 0
    ''', [partyId]);
    
    final combined = [...tx, ...cash];
    combined.sort((a, b) {
      final aDateStr = (a['created_at'] ?? a['payment_date'])?.toString();
      final bDateStr = (b['created_at'] ?? b['payment_date'])?.toString();
      final aDate = aDateStr != null ? DateTime.parse(aDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bDateStr != null ? DateTime.parse(bDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });

    final rawEntries = combined;
    final entries = rawEntries.reversed.toList(); // OLD to NEW
    
    double runningBalance = 0.0;
    bool foundInLoop = false;
    
    for (final row in entries) {
      final entry = Map<String, dynamic>.from(row);
      final amount = (entry['total'] as num?)?.toDouble() ?? 0.0;
      final entryType = entry['entry_type'];
      final ceType = entry['type'];
      final actualCreatedAt = entry['actual_created_at']?.toString() ?? entry['payment_date']?.toString() ?? '';
      final entryDateOnly = actualCreatedAt.length >= 10 ? actualCreatedAt.substring(0, 10) : actualCreatedAt;
      final isSelectedDate = entryDateOnly.compareTo(startStr) >= 0 && entryDateOnly.compareTo(endStr) <= 0;
      
      double prevBalance = runningBalance;
      double currentBalance = runningBalance;
      
      if (entry['bill_no'] == 'Opening Balance' && entryType == 'transaction') {
        runningBalance += amount;
        continue;
      }

      if (entryType == 'transaction') {
        final isReturn = entry['is_return'] == 1;
        if (isReturn) {
          currentBalance -= amount;
        } else {
          currentBalance += amount;
        }
      } else {
        currentBalance -= amount;
      }
      
      runningBalance = currentBalance;
      
      if (entryType == 'cash' && ceType == 'in' && isSelectedDate) {
         entry['party_name'] = partyName;
         entry['previous_balance'] = prevBalance;
         entry['current_balance'] = currentBalance;
         dailyRecoveries.add(entry);
         foundInLoop = true;
      }
    }
    
    if (!foundInLoop) {
      print('MISSING FROM LOOP: ' + partyName);
    }
  }

  print('Final dailyRecoveries length: ' + dailyRecoveries.length.toString());
  
  await db.close();
}
