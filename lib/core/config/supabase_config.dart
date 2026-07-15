import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:inventory_management_system/core/utils/logger_service.dart';

enum SupabaseEnvironment {
  defaultEnv,
  clientEnv,
  greenfieldEnv,
}

class SupabaseConfig {
  // 🔥 Toggle this variable to switch between configurations
  static const SupabaseEnvironment currentEnv = SupabaseEnvironment.greenfieldEnv;

  // 🔥 Toggle this to enable/disable Staff Management UI
  static const bool enableStaffManagement = false;

  // ================= DEFAULT ENV =================
  static const String _defaultUrl = 'https://csvurtjvfolyugdnznmw.supabase.co';
  static const String _defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNzdnVydGp2Zm9seXVnZG56bm13Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQzNjYzODEsImV4cCI6MjA4OTk0MjM4MX0.mPOn14PjvdJxTEDKiEQIToLJxCp1kn68AH4afZPc88I';

  // ================= CLIENT ENV =================
  static const String _clientUrl = 'https://tzjrfmcdgyxwaprydowt.supabase.co';
  static const String _clientAnonKey = 'sb_publishable_s5Xanq10Mzbl7hHNvuaFQg_Kh3NBE8_';

  // ================= GREENFIELD ENERGY ENV =================
  static const String _greenfieldUrl = 'https://lysycnaotwyofktluorn.supabase.co';
  static const String _greenfieldAnonKey = 'sb_publishable_GjrnDn7txBla-zFrWDFvsA_ewxxibgG';

  static String get url {
    switch (currentEnv) {
      case SupabaseEnvironment.defaultEnv:
        return _defaultUrl;
      case SupabaseEnvironment.clientEnv:
        return _clientUrl;
      case SupabaseEnvironment.greenfieldEnv:
        return _greenfieldUrl;
    }
  }

  static String get anonKey {
    switch (currentEnv) {
      case SupabaseEnvironment.defaultEnv:
        return _defaultAnonKey;
      case SupabaseEnvironment.clientEnv:
        return _clientAnonKey;
      case SupabaseEnvironment.greenfieldEnv:
        return _greenfieldAnonKey;
    }
  }

  static Future<void> initialize() async {
    try {
      await Supabase.initialize(url: url, anonKey: anonKey);
      AppLogger.i('Supabase initialized successfully');
    } catch (e) {
      AppLogger.e('Supabase initialization failed: $e', e);
    }
  }
}
