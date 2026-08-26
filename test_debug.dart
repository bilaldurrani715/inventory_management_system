import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final startDate = DateTime.parse('2026-08-25');
  final endDate = DateTime.parse('2026-08-25');
  
  final startStr = startDate.toIso8601String().split('T')[0];
  final endStr = endDate.toIso8601String().split('T')[0];
  
  final partyId = 16; 
  final parties = await db.rawQuery("SELECT id as party_id, name as party_name FROM parties WHERE name = 'SADIQ GS'");
  final p = parties.first;
  
  final pId = p['party_id'] as int;
  final pName = p['party_name'] as String;

  final tx = await db.rawQuery('''
    SELECT t.id, t.bill_no, t.type, t.total, t.is_return, t.salesman,
    COALESCE(t.transaction_date, t.created_at) as created_at, 'transaction' as entry_type
    FROM transactions t
    WHERE t.party_id = ? AND t.type IN ('sale','purchase') AND t.is_deleted = 0
  ''', [pId]);
  
  final cash = await db.rawQuery('''
    SELECT ce.transaction_id as id, t.bill_no, ce.type, ce.amount as total,
    COALESCE(pd.payment_date, ce.created_at) as payment_date,
    ce.created_at as actual_created_at, pd.payment_type, pd.bank_name, pd.account, pd.transaction_ref,
    'cash' as entry_type
    FROM cash_entries ce
    LEFT JOIN transactions t ON t.id = ce.transaction_id
    LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
    WHERE t.party_id = ? AND ce.is_deleted = 0 AND t.is_deleted = 0
  ''', [pId]);
  
  final combined = [...tx, ...cash];
  combined.sort((a, b) {
    final aDateStr = (a['created_at'] ?? a['payment_date'])?.toString();
    final bDateStr = (b['created_at'] ?? b['payment_date'])?.toString();
    final aDate = aDateStr != null ? DateTime.parse(aDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
    final bDate = bDateStr != null ? DateTime.parse(bDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
    return bDate.compareTo(aDate);
  });

  for (final entry in combined.reversed.toList()) {
    final amount = (entry['total'] as num?)?.toDouble() ?? 0.0;
    final entryType = entry['entry_type'];
    final ceType = entry['type'];
    final actualCreatedAt = entry['actual_created_at']?.toString() ?? entry['payment_date']?.toString() ?? '';
    final entryDateOnly = actualCreatedAt.length >= 10 ? actualCreatedAt.substring(0, 10) : actualCreatedAt;
    final isSelectedDate = entryDateOnly.compareTo(startStr) >= 0 && entryDateOnly.compareTo(endStr) <= 0;
    
    print('entryType=' + entryType.toString() + ', ceType=' + ceType.toString() + ', actualCreatedAt=' + actualCreatedAt + ', entryDateOnly=' + entryDateOnly + ', isSelectedDate=' + isSelectedDate.toString());
  }

  await db.close();
}
