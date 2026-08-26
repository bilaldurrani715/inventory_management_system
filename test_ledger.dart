import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final db = await DatabaseHelper.instance.database;
  
  // 1. Insert Party
  int partyId = await PartyDao.insertParty(
    businessId: 1,
    name: 'Hamza Test',
    type: 'customer',
    previousBalance: 10000,
  );
  
  print('Created Party ID: $partyId');
  
  // 2. Fetch Ledger
  final rawEntries = await TransactionDao.fetchPartyLedger(
      partyId: partyId,
      partyType: 'customer',
    );
    
  print('Ledger Entries: $rawEntries');
  
  // 3. Create a transaction
  int txId = await TransactionDao.createTransaction(
    businessId: 1,
    partyId: partyId,
    type: 'sale',
    total: 900,
  );
  
  print('Created TX ID: $txId');
  
  final rawEntries2 = await TransactionDao.fetchPartyLedger(
      partyId: partyId,
      partyType: 'customer',
    );
    
  print('Ledger Entries After TX: $rawEntries2');
}
