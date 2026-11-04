import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';

class AppControlStatus {
  final bool isBlocked;
  final String message;
  final String contactNumber;
  final String contactName;

  const AppControlStatus({
    this.isBlocked = false,
    this.message = 'This application has been suspended. Please contact the administrator.',
    this.contactNumber = '',
    this.contactName = 'Administrator',
  });

  AppControlStatus copyWith({
    bool? isBlocked,
    String? message,
    String? contactNumber,
    String? contactName,
  }) {
    return AppControlStatus(
      isBlocked: isBlocked ?? this.isBlocked,
      message: message ?? this.message,
      contactNumber: contactNumber ?? this.contactNumber,
      contactName: contactName ?? this.contactName,
    );
  }
}

class AppControlService {
  AppControlService._internal();
  static final AppControlService instance = AppControlService._internal();

  static const _storage = FlutterSecureStorage();
  static const _keyIsBlocked = 'app_control_is_blocked';
  static const _keyMessage = 'app_control_message';
  static const _keyContactNumber = 'app_control_contact_number';
  static const _keyContactName = 'app_control_contact_name';

  final ValueNotifier<AppControlStatus> statusNotifier =
      ValueNotifier<AppControlStatus>(const AppControlStatus());

  RealtimeChannel? _realtimeChannel;
  Timer? _pollingTimer;
  bool _initialized = false;

  /// Initialize and start real-time monitoring
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    // 1. Load cached state first (prevents bypassing block by disabling internet)
    await _loadCachedStatus();

    // 2. Fetch fresh status from Supabase
    await checkStatus();

    // 3. Subscribe to Realtime Postgres changes for instant sub-second block/unblock
    _setupRealtimeSubscription();

    // 4. Fallback periodic check every 15 seconds
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      checkStatus();
    });
  }

  /// Load cached status from secure storage
  Future<void> _loadCachedStatus() async {
    try {
      final isBlockedStr = await _storage.read(key: _keyIsBlocked);
      final message = await _storage.read(key: _keyMessage);
      final contactNumber = await _storage.read(key: _keyContactNumber);
      final contactName = await _storage.read(key: _keyContactName);

      if (isBlockedStr != null) {
        final isBlocked = isBlockedStr == '1';
        statusNotifier.value = AppControlStatus(
          isBlocked: isBlocked,
          message: message ?? 'This application has been suspended. Please contact the administrator.',
          contactNumber: contactNumber ?? '',
          contactName: contactName ?? 'Administrator',
        );
      }
    } catch (e) {
      AppLogger.w('Failed to load cached app control status: $e');
    }
  }

  /// Query the Supabase app_control table directly
  Future<AppControlStatus> checkStatus() async {
    try {
      final client = Supabase.instance.client;

      final res = await client
          .from('app_control')
          .select()
          .eq('id', 1)
          .maybeSingle();

      if (res != null) {
        await _applyRemoteData(res);
      }
    } catch (e) {
      AppLogger.i('AppControlService checkStatus: table might not exist yet ($e)');
    }
    return statusNotifier.value;
  }

  /// Apply record from Supabase and persist to local storage
  Future<void> _applyRemoteData(Map<String, dynamic> data) async {
    try {
      bool isBlocked = false;

      // Handle `is_active` (admin toggles to false to stop app)
      if (data.containsKey('is_active')) {
        final val = data['is_active'];
        if (val is bool) {
          isBlocked = !val;
        } else if (val is num) {
          isBlocked = val == 0;
        } else if (val is String) {
          isBlocked = val.toLowerCase() == 'false' || val == '0';
        }
      } else if (data.containsKey('is_enabled')) {
        final val = data['is_enabled'];
        if (val is bool) {
          isBlocked = !val;
        } else if (val is num) {
          isBlocked = val == 0;
        } else if (val is String) {
          isBlocked = val.toLowerCase() == 'false' || val == '0';
        }
      } else if (data.containsKey('is_blocked')) {
        final val = data['is_blocked'];
        if (val is bool) {
          isBlocked = val;
        } else if (val is num) {
          isBlocked = val == 1;
        } else if (val is String) {
          isBlocked = val.toLowerCase() == 'true' || val == '1';
        }
      }

      final message = data['message']?.toString() ??
          data['block_message']?.toString() ??
          'This application has been suspended. Please contact the administrator.';

      final contactNumber = data['contact_number']?.toString() ??
          data['phone']?.toString() ??
          data['admin_phone']?.toString() ??
          '';

      final contactName = data['contact_name']?.toString() ??
          data['name']?.toString() ??
          'Administrator';

      final newStatus = AppControlStatus(
        isBlocked: isBlocked,
        message: message,
        contactNumber: contactNumber,
        contactName: contactName,
      );

      statusNotifier.value = newStatus;

      // Persist to secure storage
      await _storage.write(key: _keyIsBlocked, value: isBlocked ? '1' : '0');
      await _storage.write(key: _keyMessage, value: message);
      await _storage.write(key: _keyContactNumber, value: contactNumber);
      await _storage.write(key: _keyContactName, value: contactName);

      if (isBlocked) {
        AppLogger.w('🚨 APP IS BLOCKED BY SUPABASE ADMIN! Contact: $contactNumber');
      }
    } catch (e) {
      AppLogger.e('Error applying app control data: $e', e);
    }
  }

  /// Realtime channel subscription for instant response
  void _setupRealtimeSubscription() {
    try {
      _realtimeChannel?.unsubscribe();
      _realtimeChannel = Supabase.instance.client
          .channel('public_app_control_channel')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'app_control',
            callback: (payload) {
              AppLogger.i('AppControl Realtime event: ${payload.eventType}');
              final record = payload.newRecord;
              if (record.isNotEmpty) {
                _applyRemoteData(record);
              } else {
                checkStatus();
              }
            },
          )
          .subscribe();
    } catch (e) {
      AppLogger.w('AppControl realtime channel setup error: $e');
    }
  }

  void dispose() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    if (_realtimeChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      } catch (_) {}
      _realtimeChannel = null;
    }
    _initialized = false;
  }
}

