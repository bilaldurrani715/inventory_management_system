import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:inventory_management_system/core/utils/logger_service.dart';

enum SupabaseEnvironment {
  defaultEnv,
  clientEnv,
}

class SupabaseConfig {
  // 🔥 Toggle this variable to switch between configurations
  static const SupabaseEnvironment currentEnv = SupabaseEnvironment.clientEnv;

  // 🔥 Toggle this to enable/disable Staff Management UI
  static const bool enableStaffManagement = false;

  // ================= DEFAULT ENV =================
  static const String _defaultUrl = 'https://csvurtjvfolyugdnznmw.supabase.co';
  static const String _defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNzdnVydGp2Zm9seXVnZG56bm13Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQzNjYzODEsImV4cCI6MjA4OTk0MjM4MX0.mPOn14PjvdJxTEDKiEQIToLJxCp1kn68AH4afZPc88I';

  // ================= CLIENT ENV =================
  static const String _clientUrl = 'https://tzjrfmcdgyxwaprydowt.supabase.co';
  static const String _clientAnonKey = 'sb_publishable_s5Xanq10Mzbl7hHNvuaFQg_Kh3NBE8_';

  static String get url => currentEnv == SupabaseEnvironment.defaultEnv ? _defaultUrl : _clientUrl;
  static String get anonKey => currentEnv == SupabaseEnvironment.defaultEnv ? _defaultAnonKey : _clientAnonKey;

  static Future<void> initialize() async {
    try {
      await Supabase.initialize(url: url, anonKey: anonKey);
      AppLogger.i('Supabase initialized successfully');
    } catch (e) {
      AppLogger.e('Supabase initialization failed: $e', e);
    }
  }
}
