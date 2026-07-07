import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';

enum SyncState { idle, syncing, pending, error }

class CloudSyncService {
  static final CloudSyncService _instance = CloudSyncService._internal();
  factory CloudSyncService() => _instance;
  CloudSyncService._internal();

  final _supabase = Supabase.instance.client;

  // Real-time State
  final ValueNotifier<SyncState> state = ValueNotifier(SyncState.idle);
  final ValueNotifier<double> progress = ValueNotifier(0.0);
  final ValueNotifier<int> syncedCount = ValueNotifier(0);
  final ValueNotifier<String> currentAction = ValueNotifier('');
  final ValueNotifier<int> syncFinishedTrigger = ValueNotifier(
    0,
  ); // 🔥 Notifies UI to refresh

  static const List<String> _syncTables = [
    'users',
    'businesses',
    'parties',
    'products',
    'product_custom_fields',
    'product_custom_values',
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
    'direct_sales',
    'transaction_charges',
    'product_units',
    'cash_ledger',
    'app_settings',
    'devices',
  ];

  /// Mapping of Local ID columns to Parent Tables for UUID resolution during sync
  static const Map<String, Map<String, String>> _tableRelations = {
    'parties': {'business_id': 'businesses'},
    'products': {'business_id': 'businesses'},
    'product_custom_fields': {'business_id': 'businesses'},
    'product_custom_values': {
      'product_id': 'products',
      'field_id': 'product_custom_fields',
    },
    'accounts': {'business_id': 'businesses'},
    'stock_batches': {
      'product_id': 'products',
      'supplier_id': 'parties',
      'source_transaction_id': 'transactions',
    },
    'transactions': {'business_id': 'businesses', 'party_id': 'parties'},
    'transaction_items': {
      'transaction_id': 'transactions',
      'product_id': 'products',
      'batch_id': 'stock_batches',
    },
    'stock_transactions': {
      'product_id': 'products',
      'transaction_id': 'transactions',
    },
    'payment_details': {'transaction_id': 'transactions'},
    'cash_entries': {
      'transaction_id': 'transactions',
      'payment_detail_id': 'payment_details',
    },
    'journal_entries': {'business_id': 'businesses'},
    'journal_lines': {
      'journal_entry_id': 'journal_entries',
      'account_id': 'accounts',
    },
    'direct_sales': {
      'supplier_id': 'parties',
      'customer_id': 'parties',
      'product_id': 'products',
    },
    'transaction_charges': {'transaction_id': 'transactions'},
    'product_units': {'product_id': 'products'},
    'cash_ledger': {
      'ref_id': 'transactions',
    }, // Assuming ref_id is transaction_id for cash_ledger sync
  };

  /// Push local changes to Supabase
  Future<void> pushChanges({
    Function(String table, int progress, int total, int syncedCount)?
    onProgress,
  }) async {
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

        final bool isAppSettings = table == 'app_settings';
        if (!isAppSettings) {
          data.remove('id');
        } else {
          data['user_id'] = _supabase.auth.currentUser?.id;
        }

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

              if (parentId != null) {
                final parentRes = await db.query(
                  parentTable,
                  columns: ['uuid'],
                  where: 'id = ?',
                  whereArgs: [parentId],
                  limit: 1,
                );
                if (parentRes.isNotEmpty) {
                  final uuidCol = idCol.replaceFirst('_id', '_uuid');
                  data[uuidCol] = parentRes.first['uuid'];
                }
              }
            }
          }

          final conflictTarget = isAppSettings ? 'id' : 'uuid';
          try {
            await _supabase
                .from(table)
                .upsert(data, onConflict: conflictTarget);
          } on PostgrestException catch (e) {
            // 🚀 If cloud is missing 'password' column, retry by mapping password back to pin for legacy cloud compatibility
            if (isAppSettings &&
                e.code == '42703' &&
                data.containsKey('password')) {
              final legacyData = Map<String, dynamic>.from(data);
              legacyData['pin'] = data['password'];
              legacyData.remove('password');
              await _supabase
                  .from(table)
                  .upsert(legacyData, onConflict: conflictTarget);
            } else {
              rethrow;
            }
          }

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
    final db = await DatabaseHelper.instance.database;
    int totalSynced = 0;

    final settings = await db.query('app_settings', where: 'id = 1', limit: 1);
    final lastSyncStr = !forceFullDownload && settings.isNotEmpty
        ? settings.first['last_sync_time'] as String?
        : null;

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
        if (lastSyncStr != null) {
          query = query.gt('updated_at', lastSyncStr);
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
          final uuid = remoteRow['uuid'];
          final id = remoteRow['id'];
          final isAppSettings = table == 'app_settings';

          try {
            // For app_settings, we must match by ID (primary key) because it's a singleton
            final local = isAppSettings
                ? await db.query(
                    table,
                    where: 'id = ?',
                    whereArgs: [id],
                    limit: 1,
                  )
                : await db.query(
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

            // 🚀 Migration Support: If remote has 'pin' but not 'password', map it
            if (isAppSettings &&
                !data.containsKey('password') &&
                data.containsKey('pin')) {
              data['password'] = data['pin'];
            }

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
                    // To prevent using a stale numeric ID from another device, nullify it.
                    data[idCol] = null;

                    // 🔥 Resiliency: If this is business_id and mapping failed, default to first business if only one exists.
                    if (idCol == 'business_id') {
                      final allBusinesses = await db.query(
                        'businesses',
                        columns: ['id'],
                        where: 'is_deleted = 0',
                      );
                      if (allBusinesses.isNotEmpty) {
                        // Default to the first business if mapping failed (usually there's only one)
                        data[idCol] = allBusinesses.first['id'];
                      }
                    }
                  }
                } else {
                  // If remote didn't provide a UUID, we must NOT use the remote numeric ID
                  data[idCol] = null;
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
              await db.insert(table, data);
            } else {
              final localUpdatedAtStr = local.first['updated_at'] as String?;
              final remoteUpdatedAtStr = remoteRow['updated_at'] as String?;

              if (forceFullDownload ||
                  (localUpdatedAtStr != null && remoteUpdatedAtStr != null)) {
                bool shouldUpdate = forceFullDownload;
                if (!shouldUpdate) {
                  final localUpdatedAt = DateTime.parse(localUpdatedAtStr!);
                  final remoteUpdatedAt = DateTime.parse(remoteUpdatedAtStr!);
                  shouldUpdate = remoteUpdatedAt.isAfter(localUpdatedAt);
                }

                if (shouldUpdate) {
                  data['is_synced'] = 1;

                  if (isAppSettings) {
                    await db.update(
                      table,
                      data,
                      where: 'id = ?',
                      whereArgs: [id],
                    );
                  } else {
                    await db.update(
                      table,
                      data,
                      where: 'uuid = ?',
                      whereArgs: [uuid],
                    );
                  }
                }
              }
            }
            totalSynced++;
          } catch (e) {
            AppLogger.e(
              '❌ Sync Error in table [$table] for row [${remoteRow['uuid']}]: $e',
              e,
            );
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

    await db.update('app_settings', {
      'last_sync_time': DateTime.now().toIso8601String(),
    }, where: 'id = 1');

    // 🔥 Notify all screens that sync has finished and data should be reloaded
    syncFinishedTrigger.value++;
  }

  /// Full Sync (Push then Pull)
  Future<void> sync({
    Function(String status, double percentage, int syncedCount)? onProgress,
  }) async {
    if (state.value == SyncState.syncing) return;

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
}
