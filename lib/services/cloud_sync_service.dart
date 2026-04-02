import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  static const List<String> _syncTables = [
    'users',
    'businesses',
    'parties',
    'products',
    'app_settings',
    'devices',
    'accounts',
    'stock_batches',       // Pull before items
    'transactions',        // Pull before items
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
    'cash_ledger'
  ];

  /// Push local changes to Supabase
  Future<void> pushChanges({Function(String table, int progress, int total, int syncedCount)? onProgress}) async {
    final db = await DatabaseHelper.instance.database;
    int totalSynced = 0;

    for (int i = 0; i < _syncTables.length; i++) {
      final table = _syncTables[i];
      if (onProgress != null) {
        onProgress(table, i, _syncTables.length, totalSynced);
      }

      final unsynced = await db.query(
        table,
        where: 'is_synced = 0',
      );

      print('Pushing $table: ${unsynced.length} records');

      for (final row in unsynced) {
        final data = Map<String, dynamic>.from(row);
        
        final bool isAppSettings = table == 'app_settings';
        if (!isAppSettings) {
          data.remove('id');
        }
        
        try {
          final conflictTarget = isAppSettings ? 'id' : 'uuid';
          await _supabase.from(table).upsert(data, onConflict: conflictTarget);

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
          print('Error syncing row in $table (uuid: ${row['uuid']}): $e');
          // Continue to next row even if one fails
        }
      }
    }
  }

  /// Pull remote changes from Supabase
  Future<void> pullChanges({
    bool forceFullDownload = false,
    Function(String table, int progress, int total, int syncedCount)? onProgress,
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
                ? await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1)
                : await db.query(table, where: 'uuid = ?', whereArgs: [uuid], limit: 1);

            if (local.isEmpty) {
              final data = Map<String, dynamic>.from(remoteRow);
              data['is_synced'] = 1;
              await db.insert(table, data);
            } else {
              final localUpdatedAtStr = local.first['updated_at'] as String?;
              final remoteUpdatedAtStr = remoteRow['updated_at'] as String?;

              if (forceFullDownload || (localUpdatedAtStr != null && remoteUpdatedAtStr != null)) {
                bool shouldUpdate = forceFullDownload;
                if (!shouldUpdate) {
                  final localUpdatedAt = DateTime.parse(localUpdatedAtStr!);
                  final remoteUpdatedAt = DateTime.parse(remoteUpdatedAtStr!);
                  shouldUpdate = remoteUpdatedAt.isAfter(localUpdatedAt);
                }

                if (shouldUpdate) {
                  final data = Map<String, dynamic>.from(remoteRow);
                  data['is_synced'] = 1;
                  
                  if (isAppSettings) {
                    await db.update(table, data, where: 'id = ?', whereArgs: [id]);
                  } else {
                    await db.update(table, data, where: 'uuid = ?', whereArgs: [uuid]);
                  }
                }
              }
            }
            totalSynced++;
          } catch (e) {
            print('Error pulling row in $table (uuid: $uuid, id: $id): $e');
            // Record failure but continue with next row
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

    await db.update(
      'app_settings',
      {'last_sync_time': DateTime.now().toIso8601String()},
      where: 'id = 1',
    );
  }

  /// Full Sync (Push then Pull)
  Future<void> sync({Function(String status, double percentage, int syncedCount)? onProgress}) async {
    if (state.value == SyncState.syncing) return;
    
    state.value = SyncState.syncing;
    progress.value = 0.0;
    syncedCount.value = 0;
    
    try {
      await pushChanges(onProgress: (table, idx, total, count) {
        currentAction.value = 'Pushing $table...';
        progress.value = (idx / (total * 2.0));
        syncedCount.value = count;
        if (onProgress != null) onProgress(currentAction.value, progress.value, count);
      });

      final pushCount = syncedCount.value;

      await pullChanges(onProgress: (table, idx, total, count) {
        double base = 0.5;
        currentAction.value = 'Pulling $table...';
        progress.value = base + (idx / (total * 2.0));
        syncedCount.value = pushCount + count;
        if (onProgress != null) onProgress(currentAction.value, progress.value, count);
      });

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
      final res = await db.rawQuery('SELECT COUNT(*) as cnt FROM $table WHERE is_synced = 0');
      final count = (res.first['cnt'] as num?)?.toInt() ?? 0;
      if (count > 0) {
        print('Sync Pending: Table $table has $count unsynced rows');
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
