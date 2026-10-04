import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';

enum SyncState { idle, syncing, pending, error }

class CloudSyncService {
  static final CloudSyncService _instance = CloudSyncService._internal();
  factory CloudSyncService() => _instance;
  CloudSyncService._internal();

  final _supabase = Supabase.instance.client;

  Timer? _debounceTimer;
  Timer? _periodicSyncTimer;

  // Real-time State
  final ValueNotifier<SyncState> state = ValueNotifier(SyncState.idle);
  final ValueNotifier<double> progress = ValueNotifier(0.0);
  final ValueNotifier<int> syncedCount = ValueNotifier(0);
  final ValueNotifier<String> currentAction = ValueNotifier('');
  final ValueNotifier<int> syncFinishedTrigger = ValueNotifier(
    0,
  ); // 🔥 Notifies UI to refresh

  static const List<String> _syncTables = [
    'businesses',
    'business_settings',
    'business_features',
    'users',
    'parties',
    'investors',
    'products',
    'product_custom_fields',
    'product_custom_values',
    'product_materials',
    'accounts',
    'transactions', // 🚀 Transactions MUST be before stock_batches/items
    'stock_batches',
    'transaction_items',
    'stock_transactions',
    'payment_details',
    'cash_entries',
    'journal_entries',
    'journal_lines',
    'expenses',
    'investor_transactions',
    'bank_accounts',
    'bank_transactions',
    'direct_sales',
    'transaction_charges',
    'product_units',
    'cash_ledger',
    'qarza_persons',
    'qarza_transactions',
    'devices',
  ];

  static const Map<String, Map<String, String>> _tableRelations = {
    'users': {'assigned_business_id': 'businesses'},
    'parties': {'business_id': 'businesses'},
    'investors': {'business_id': 'businesses'},
    'investor_transactions': {'investor_id': 'investors'},
    'qarza_persons': {'business_id': 'businesses'},
    'qarza_transactions': {
      'business_id': 'businesses',
      'person_id': 'qarza_persons',
      'bank_account_id': 'bank_accounts',
    },
    'products': {'business_id': 'businesses'},
    'product_custom_fields': {'business_id': 'businesses'},
    'product_custom_values': {
      'product_id': 'products',
      'field_id': 'product_custom_fields',
    },
    'product_materials': {
      'business_id': 'businesses',
      'parent_product_id': 'products',
      'material_product_id': 'products',
    },
    'accounts': {'business_id': 'businesses'},
    'stock_batches': {
      'business_id': 'businesses',
      'product_id': 'products',
      'supplier_id': 'parties',
      'investor_id': 'investors',
      'source_transaction_id': 'transactions',
    },
    'transactions': {'business_id': 'businesses', 'party_id': 'parties'},
    'transaction_items': {
      'transaction_id': 'transactions',
      'product_id': 'products',
      'batch_id': 'stock_batches',
    },
    'stock_transactions': {
      'business_id': 'businesses',
      'product_id': 'products',
      'transaction_id': 'transactions',
    },
    'payment_details': {
      'business_id': 'businesses',
      'transaction_id': 'transactions',
    },
    'cash_entries': {
      'business_id': 'businesses',
      'transaction_id': 'transactions',
      'payment_detail_id': 'payment_details',
    },
    'journal_entries': {'business_id': 'businesses'},
    'journal_lines': {
      'journal_entry_id': 'journal_entries',
      'account_id': 'accounts',
    },
    'direct_sales': {
      'business_id': 'businesses',
      'supplier_id': 'parties',
      'customer_id': 'parties',
      'product_id': 'products',
      'bank_account_id': 'bank_accounts',
    },
    'transaction_charges': {
      'business_id': 'businesses',
      'transaction_id': 'transactions',
    },
    'product_units': {'product_id': 'products'},
    'cash_ledger': {
      'business_id': 'businesses',
      'ref_id': 'transactions',
    },
    'expenses': {'business_id': 'businesses'},
    'business_settings': {'business_id': 'businesses'},
    'business_features': {'business_id': 'businesses'},
    'bank_accounts': {'business_id': 'businesses'},
    'bank_transactions': {
      'business_id': 'businesses',
      'account_id': 'bank_accounts',
    },
  };

  /// Push local changes to Supabase
  Future<void> pushChanges({
    Function(String table, int progress, int total, int syncedCount)?
    onProgress,
  }) async {
    // 🛡️ GUARD: Verify we have a valid auth session before pushing.
    final session = _supabase.auth.currentSession;
    if (session == null) {
      throw Exception(
        'Cloud sync failed: No active login session. Please log out and log back in.',
      );
    }

    final expiresAt = session.expiresAt;
    if (expiresAt != null) {
      final expiryTime = DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000);
      if (expiryTime.isBefore(DateTime.now())) {
        try {
          await _supabase.auth.refreshSession();
        } catch (e) {
          throw Exception(
            'Cloud sync failed: Your session has expired and could not be refreshed. Please log out and log back in.',
          );
        }
      }
    }

    final db = await DatabaseHelper.instance.database;
    int totalSynced = 0;

    for (int i = 0; i < _syncTables.length; i++) {
      final table = _syncTables[i];
      if (onProgress != null) {
        onProgress(table, i, _syncTables.length, totalSynced);
      }

      final unsynced = await db.query(table, where: 'is_synced = 0');

      for (final row in unsynced) {
        final data = Map<String, dynamic>.from(row);

        data.remove('id');

        try {
          // 🔎 RESOLVE RELATIONSHIPS (IDs -> UUIDs)
          if (_tableRelations.containsKey(table)) {
            final relations = _tableRelations[table]!;
            for (final entry in relations.entries) {
              final idCol = entry.key;
              var parentTable = entry.value;
              final parentId = row[idCol];

              // Special handling for polymorphic columns
              if (table == 'cash_ledger' && idCol == 'ref_id') {
                final source = row['source']?.toString().toUpperCase();
                if (source == 'EXPENSE') {
                  parentTable = 'expenses';
                } else {
                  parentTable = 'transactions';
                }
              }

              final uuidCol = idCol.replaceFirst('_id', '_uuid');
              if (parentId != null) {
                final parentRes = await db.query(
                  parentTable,
                  columns: ['uuid'],
                  where: 'id = ?',
                  whereArgs: [parentId],
                  limit: 1,
                );
                if (parentRes.isNotEmpty) {
                  data[uuidCol] = parentRes.first['uuid'];
                }
              }

              // 🔥 RESILIENCY FOR business_id: If business_uuid is still null, fallback to the default local business UUID
              if ((idCol == 'business_id' || idCol == 'assigned_business_id') &&
                  (data[uuidCol] == null || data[uuidCol].toString().isEmpty)) {
                final allBusinesses = await db.query(
                  'businesses',
                  columns: ['uuid'],
                  where: 'is_deleted = 0',
                  limit: 1,
                );
                if (allBusinesses.isNotEmpty) {
                  data[uuidCol] = allBusinesses.first['uuid'];
                }
              }

              // 🚀 Remove the local integer ID column so we don't send it to Supabase
              data.remove(idCol);
            }
          }

          const conflictTarget = 'uuid';
          await _supabase
              .from(table)
              .upsert(data, onConflict: conflictTarget);

          await db.update(
            table,
            {'is_synced': 1},
            where: 'uuid = ?',
            whereArgs: [row['uuid']],
          );
          totalSynced++;
          if (onProgress != null) {
            onProgress(table, i, _syncTables.length, totalSynced);
          }
        } catch (e) {
          AppLogger.e(
            '❌ Sync Push Error in table [$table] for row [${row['uuid']}]: $e',
            e,
          );
          // Continue to next row even if one fails
        }
      }
    }
  }

  /// Pull remote changes from Supabase
  Future<void> pullChanges({
    bool forceFullDownload = false,
    Function(String table, int progress, int total, int syncedCount)?
    onProgress,
  }) async {
    // 🛡️ GUARD: Verify we have a valid auth session before pulling.
    // Without a valid session, RLS blocks all data, causing parent tables to
    // return 0 rows and cascading "missing parent" errors for every child table.
    final session = _supabase.auth.currentSession;
    if (session == null) {
      throw Exception(
        'Cloud sync failed: No active login session. Please log out and log back in.',
      );
    }

    // Check if the token is expired
    final expiresAt = session.expiresAt;
    if (expiresAt != null) {
      final expiryTime = DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000);
      if (expiryTime.isBefore(DateTime.now())) {
        // Try to refresh the session
        try {
          await _supabase.auth.refreshSession();
        } catch (e) {
          throw Exception(
            'Cloud sync failed: Your session has expired and could not be refreshed. Please log out and log back in.',
          );
        }
      }
    }

    final db = await DatabaseHelper.instance.database;
    int totalSynced = 0;

    final settings = await db.query('app_settings', where: 'id = 1', limit: 1);
    final lastSyncStr = !forceFullDownload && settings.isNotEmpty
        ? settings.first['last_sync_time'] as String?
        : null;

    String? lastSyncFilter;
    if (lastSyncStr != null) {
      try {
        final dt = DateTime.parse(lastSyncStr).toUtc().subtract(const Duration(minutes: 30));
        lastSyncFilter = dt.toIso8601String();
      } catch (_) {
        lastSyncFilter = null;
      }
    }

    for (int i = 0; i < _syncTables.length; i++) {
      final table = _syncTables[i];
      bool hasMore = true;
      int offset = 0;
      const int pageSize = 1000;

      while (hasMore) {
        if (onProgress != null) {
          onProgress(table, i, _syncTables.length, totalSynced);
        }

        var query = _supabase.from(table).select();
        if (lastSyncFilter != null) {
          query = query.gt('updated_at', lastSyncFilter);
        }

        // Apply pagination with explicit ordering for consistency
        final remoteData = await query
            .order('uuid', ascending: true)
            .range(offset, offset + pageSize - 1);

        if (remoteData.isEmpty) {
          hasMore = false;
          break;
        }

        for (final remoteRow in remoteData) {
          final uuid = remoteRow['uuid'] as String?;
          if (uuid == null) continue;

          try {
            final local = await db.query(
              table,
              where: 'uuid = ?',
              whereArgs: [uuid],
              limit: 1,
            );

            // 🔎 RESOLVE RELATIONSHIPS (UUIDs -> Local IDs)
            final data = Map<String, dynamic>.from(remoteRow);

            // 🔥 CRITICAL: Remove remote primary key 'id' to let local SQLite auto-increment.
            // This prevents conflicts between different device ID ranges.
            data.remove('id');

            if (_tableRelations.containsKey(table)) {
              final relations = _tableRelations[table]!;
              for (final entry in relations.entries) {
                final idCol = entry.key;
                var parentTable = entry.value;
                final uuidCol = idCol.replaceFirst('_id', '_uuid');
                final parentUuid = remoteRow[uuidCol];

                // Special handling for polymorphic columns
                if (table == 'cash_ledger' && idCol == 'ref_id') {
                  final source = remoteRow['source']?.toString().toUpperCase();
                  if (source == 'EXPENSE') {
                    parentTable = 'expenses';
                  } else {
                    parentTable = 'transactions';
                  }
                }

                if (parentUuid != null) {
                  final parentRes = await db.query(
                    parentTable,
                    columns: ['id'],
                    where: 'uuid = ?',
                    whereArgs: [parentUuid],
                    limit: 1,
                  );
                  if (parentRes.isNotEmpty) {
                    data[idCol] = parentRes.first['id'];
                  } else {
                    // 🚨 UUID mapping failed.
                    data[idCol] = null;

                    // 🔥 Resiliency: If this is business_id and mapping failed, default to first business if only one exists.
                    if (idCol == 'business_id' || idCol == 'assigned_business_id') {
                      final allBusinesses = await db.query(
                        'businesses',
                        columns: ['id'],
                        where: 'is_deleted = 0',
                      );
                      if (allBusinesses.isNotEmpty) {
                        data[idCol] = allBusinesses.first['id'];
                      }
                    }
                  }
                } else {
                  // 🔥 If parentUuid is null but column is business_id, fallback to first local business
                  if (idCol == 'business_id' || idCol == 'assigned_business_id') {
                    final allBusinesses = await db.query(
                      'businesses',
                      columns: ['id'],
                      where: 'is_deleted = 0',
                    );
                    if (allBusinesses.isNotEmpty) {
                      data[idCol] = allBusinesses.first['id'];
                    }
                  }
                }

                // Check if mapping failed for a required NOT NULL column
                final bool isNotNullColumn = (table == 'stock_batches' && idCol == 'product_id') ||
                                             (table == 'transaction_items' && (idCol == 'transaction_id' || idCol == 'product_id')) ||
                                             (table == 'payment_details' && idCol == 'transaction_id') ||
                                             (table == 'cash_entries' && idCol == 'transaction_id') ||
                                             (table == 'journal_lines' && (idCol == 'journal_entry_id' || idCol == 'account_id')) ||
                                             (table == 'product_units' && idCol == 'product_id');

                if (data[idCol] == null && isNotNullColumn) {
                  throw Exception('Skipping row because required relation $idCol (parent uuid: $parentUuid) is missing in local DB.');
                }

                // Important: Remove the UUID column before inserting into local SQLite
                data.remove(uuidCol);
              }
            }

            // 🛡️ FILTER: Only keep columns that actually exist in the local SQLite table
            final List<Map<String, dynamic>> tableInfo = await db.rawQuery(
              'PRAGMA table_info($table)',
            );
            final localColumns = tableInfo
                .map((c) => c['name'] as String)
                .toSet();
            data.removeWhere((key, value) => !localColumns.contains(key));

            if (local.isEmpty) {
              data['is_synced'] = 1;
              data['is_deleted'] ??= 0;
              await db.insert(
                table,
                data,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            } else {
              final localUpdatedAtStr = local.first['updated_at'] as String?;
              final remoteUpdatedAtStr = remoteRow['updated_at'] as String?;

              bool shouldUpdate = forceFullDownload;
              if (!shouldUpdate) {
                if (localUpdatedAtStr != null && remoteUpdatedAtStr != null) {
                  try {
                    final localUpdatedAt = DateTime.parse(localUpdatedAtStr).toUtc();
                    final remoteUpdatedAt = DateTime.parse(remoteUpdatedAtStr).toUtc();
                    shouldUpdate = remoteUpdatedAt.isAfter(localUpdatedAt) ||
                        remoteUpdatedAt.difference(localUpdatedAt).abs().inSeconds > 2;
                  } catch (_) {
                    shouldUpdate = true;
                  }
                } else {
                  shouldUpdate = true;
                }
              }

              if (shouldUpdate) {
                data['is_synced'] = 1;
                data['is_deleted'] ??= 0;

                await db.update(
                  table,
                  data,
                  where: 'uuid = ?',
                  whereArgs: [uuid],
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }
            totalSynced++;
          } catch (e) {
            final errorStr = e.toString();
            if (errorStr.contains('Skipping row because required relation')) {
              AppLogger.w('⚠️ $errorStr');
            } else {
              AppLogger.e(
                '❌ Sync Error in table [$table] for row [${remoteRow['uuid']}]: $e',
                e,
              );
            }
          }
        }

        if (remoteData.length < pageSize) {
          hasMore = false;
        } else {
          offset += pageSize;
        }

        if (onProgress != null) {
          onProgress(table, i, _syncTables.length, totalSynced);
        }
      }
    }

    // 🔥 CRITICAL: Automatically recalculate all party balances from ledger
    final parties = await db.query('parties', where: 'is_deleted = 0');
    for (var party in parties) {
      final id = party['id'] as int;
      final type = party['type'] as String;

      final salesRes = await db.rawQuery('''
        SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) AS total
        FROM transactions
        WHERE party_id = ? AND type = 'sale' AND is_deleted = 0
      ''', [id]);
      final double sales = (salesRes.first['total'] as num?)?.toDouble() ?? 0.0;

      final purRes = await db.rawQuery('''
        SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) AS total
        FROM transactions
        WHERE party_id = ? AND type = 'purchase' AND is_deleted = 0
      ''', [id]);
      final double purchases = (purRes.first['total'] as num?)?.toDouble() ?? 0.0;

      final cashInRes = await db.rawQuery('''
        SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) AS total
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.party_id = ? AND c.type = 'in' AND t.is_deleted = 0 AND c.is_deleted = 0
      ''', [id]);
      final double cashIn = (cashInRes.first['total'] as num?)?.toDouble() ?? 0.0;

      final cashOutRes = await db.rawQuery('''
        SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) AS total
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.party_id = ? AND c.type = 'out' AND t.is_deleted = 0 AND c.is_deleted = 0
      ''', [id]);
      final double cashOut = (cashOutRes.first['total'] as num?)?.toDouble() ?? 0.0;

      double balance = 0.0;
      if (type == 'customer') {
        balance = sales - purchases - cashIn + cashOut;
      } else {
        balance = purchases - sales - cashOut + cashIn;
      }

      await db.update('parties', {
        'balance': balance,
      }, where: 'id = ?', whereArgs: [id]);
    }

    await db.update('app_settings', {
      'last_sync_time': DateTime.now().toUtc().toIso8601String(),
    }, where: 'id = 1');

    // 🔥 CRITICAL: If current user is blocked on remote, force immediate lock
    await UserDao.forceLockIfBlocked();

    // 🔥 Notify all screens that sync has finished and data should be reloaded
    syncFinishedTrigger.value++;
  }

  /// Full Sync (Push then Pull)
  Future<void> sync({
    Function(String status, double percentage, int syncedCount)? onProgress,
  }) async {
    if (state.value == SyncState.syncing) return;

    final session = _supabase.auth.currentSession;
    if (session == null) {
      AppLogger.i('Cloud sync skipped: No active cloud login session.');
      state.value = SyncState.idle;
      return;
    }

    state.value = SyncState.syncing;
    progress.value = 0.0;
    syncedCount.value = 0;

    try {
      await pushChanges(
        onProgress: (table, idx, total, count) {
          currentAction.value = 'Pushing $table...';
          progress.value = (idx / (total * 2.0));
          syncedCount.value = count;
          if (onProgress != null) {
            onProgress(currentAction.value, progress.value, count);
          }
        },
      );

      final pushCount = syncedCount.value;

      await pullChanges(
        onProgress: (table, idx, total, count) {
          double base = 0.5;
          currentAction.value = 'Pulling $table...';
          progress.value = base + (idx / (total * 2.0));
          syncedCount.value = pushCount + count;
          if (onProgress != null) {
            onProgress(currentAction.value, progress.value, count);
          }
        },
      );

      // Security check right after sync completes
      await UserDao.forceLockIfBlocked();

      state.value = SyncState.idle;
      progress.value = 1.0;
      currentAction.value = 'Complete';
      if (onProgress != null) onProgress('Complete', 1.0, 0);
    } catch (e) {
      state.value = SyncState.error;
      currentAction.value = 'Error: $e';
      rethrow;
    }
  }

  /// Check for any unsynced changes locally
  Future<void> checkStatus() async {
    if (state.value == SyncState.syncing) return;

    // Periodically verify user blocked status against remote
    UserDao.checkRemoteUserBlockedStatus();

    final db = await DatabaseHelper.instance.database;
    int unsyncedTotal = 0;

    for (final table in _syncTables) {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as cnt FROM $table WHERE is_synced = 0',
      );
      final count = (res.first['cnt'] as num?)?.toInt() ?? 0;
      if (count > 0) {
        unsyncedTotal += count;
        // Don't break yet, let's see ALL pending tables in the log
      }
    }

    if (unsyncedTotal > 0) {
      state.value = SyncState.pending;
    } else {
      state.value = SyncState.idle;
    }
  }

  /// 🔥 Triggers an asynchronous debounced auto-sync (default delay: 1000ms)
  void triggerAutoSync([Duration delay = const Duration(milliseconds: 1000)]) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(delay, () {
      final session = _supabase.auth.currentSession;
      if (session == null) return;
      if (state.value != SyncState.syncing) {
        sync().catchError((e) {
          AppLogger.w('Auto-sync background warning: $e');
        });
      }
    });
  }

  /// 🔄 Starts periodic background sync (polls every 30 seconds while app is active)
  void startPeriodicSync({Duration interval = const Duration(seconds: 30)}) {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = Timer.periodic(interval, (_) {
      final session = _supabase.auth.currentSession;
      if (session == null) return;
      if (state.value != SyncState.syncing) {
        sync().catchError((e) {
          AppLogger.w('Periodic background sync warning: $e');
        });
      }
    });
  }

  /// Stops periodic background sync
  void stopPeriodicSync() {
    _periodicSyncTimer?.cancel();
    _periodicSyncTimer = null;
  }
}

