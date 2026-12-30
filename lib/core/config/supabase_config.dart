import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:inventory_management_system/core/utils/logger_service.dart';

enum SupabaseEnvironment {
  ibrahimEnv,
  defaultEnv,
  shahNadirEnv,
  najidEnv,
  greenfieldEnv,
  masterAutosBannuEnv,
  khanbazEnv,
  sufyanAndBrothersEnv,
  clientTestEnv,
  internalTestingEnv,
  razaAndAhmadEnv,
  salmanMobileEnv,
  inamKhattakEnv,
}

class SupabaseConfig {
  // 🔥 Toggle this variable to switch between configurations
  static const SupabaseEnvironment currentEnv = SupabaseEnvironment.internalTestingEnv;

  // 🔥 Toggle this to enable/disable Staff Management UI
  static const bool enableStaffManagement = false;

  // ================= IBRAHIM ENV =================
  static const String _ibrahimUrl = 'https://tdhmnfhtwvzgjmwjqabq.supabase.co';
  static const String _ibrahimAnonKey =
      'sb_publishable_9OZW3wleVX684TseKuTuQg_2JDPI1ra';

  // ================= SHAH NADIR ENV =================
  static const String _shahNadirUrl = 'https://znlbgetagbzmjlkwmsww.supabase.co';
  static const String _shahNadirAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpubGJnZXRhZ2J6bWpsa3dtc3d3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODgzMzg5NjcsImV4cCI6MjEwMzkxNDk2N30.fv2GI60jKOed_4T5sCbdvBkkcjNRcLmTPa4RJ3D5_ek';

  // ================= DEFAULT ENV =================
  static const String _defaultUrl = 'https://csvurtjvfolyugdnznmw.supabase.co';
  static const String _defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNzdnVydGp2Zm9seXVnZG56bm13Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQzNjYzODEsImV4cCI6MjA4OTk0MjM4MX0.mPOn14PjvdJxTEDKiEQIToLJxCp1kn68AH4afZPc88I';

  // ================= Nijad ENV =================
  static const String _nijadUrl = 'https://tzjrfmcdgyxwaprydowt.supabase.co';
  static const String _nijadAnonKey = 'sb_publishable_s5Xanq10Mzbl7hHNvuaFQg_Kh3NBE8_';

  // ================= GREENFIELD ENERGY ENV =================
  static const String _greenfieldUrl = 'https://lysycnaotwyofktluorn.supabase.co';
  static const String _greenfieldAnonKey = 'sb_publishable_GjrnDn7txBla-zFrWDFvsA_ewxxibgG';

  // ================= MASTER AUTOS BANNU ENV =================
  static const String _masterAutosBannuUrl =
      'https://joqnmdqevqwbzhdokppk.supabase.co';
  static const String _masterAutosBannuAnonKey =
      'sb_publishable__X7BLlCyeDtvzRviCelTYA_VAKBqC3-';

  // ================= KHANBAZ ENV =================
  static const String _khanbazUrl = 'https://fvmqavihxvcrgoqtuzxj.supabase.co';
  static const String _khanbazAnonKey =
      'sb_publishable_RB-zBRh-3yWY0hh0K-hWag_gkXhlBT_';

  // ================= SUFYAN AND BROTHERS ENV =================
  static const String _sufyanAndBrothersUrl = 'https://llhptiiijqvhusyjdvms.supabase.co';
  static const String _sufyanAndBrothersAnonKey =
      'sb_publishable_Cf22S8zi3UyGelLX-G0kzA_J-1kqwG5';

  // ================= CLIENT TEST ENV =================
  static const String _clientTestUrl = 'https://hhmjgeckkcsqqmyudryq.supabase.co';
  static const String _clientTestAnonKey =
      'sb_publishable_SUXA2TKAGlyY8_gfvVr3ww_Cczr4bh8';

  // ================= INTERNAL TESTING ENV =================
  static const String _internalTestingUrl =
      'https://hcbiyyjbsxhtlquqotrd.supabase.co';
  static const String _internalTestingAnonKey =
      'sb_publishable_JF1ge90TP7G4ZdDBmu8yFw_2vq7vlIk';

  // ================= RAZA AND AHMAD ENV =================
  static const String _razaAndAhmadUrl =
      'https://swgipzmshlrqdnxznmuh.supabase.co';
  static const String _razaAndAhmadAnonKey =
      'sb_publishable_9uBTi1hMW2AdmIdPDa5RLQ_L7-m7CHm';

  // ================= SALMAN MOBILE ENV =================
  static const String _salmanMobileUrl =
      'https://mjcgynxflwesvqnadgwq.supabase.co';
  static const String _salmanMobileAnonKey =
      'sb_publishable_Dux3LlsALWJaM2bciDPAqA_p8Jwd7AR';

  // ================= INAM KHATTAK ENV =================
  static const String _inamKhattakUrl =
      'https://abyseetipkrwtsecuygt.supabase.co';
  static const String _inamKhattakAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFieXNlZXRpcGtyd3RzZWN1eWd0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzU3MTczNjUsImV4cCI6MjA5MTI5MzM2NX0.sgdUm5A9vYgbbtE7FSbyCad3Dc_psAe0RRNDGE_6kdg';

  static String get url {
    switch (currentEnv) {
      case SupabaseEnvironment.ibrahimEnv:
        return _ibrahimUrl;
      case SupabaseEnvironment.shahNadirEnv:
        return _shahNadirUrl;
      case SupabaseEnvironment.defaultEnv:
        return _defaultUrl;
      case SupabaseEnvironment.najidEnv:
        return _nijadUrl;
      case SupabaseEnvironment.greenfieldEnv:
        return _greenfieldUrl;
      case SupabaseEnvironment.masterAutosBannuEnv:
        return _masterAutosBannuUrl;
      case SupabaseEnvironment.khanbazEnv:
        return _khanbazUrl;
      case SupabaseEnvironment.sufyanAndBrothersEnv:
        return _sufyanAndBrothersUrl;
      case SupabaseEnvironment.clientTestEnv:
        return _clientTestUrl;
      case SupabaseEnvironment.internalTestingEnv:
        return _internalTestingUrl;
      case SupabaseEnvironment.razaAndAhmadEnv:
        return _razaAndAhmadUrl;
      case SupabaseEnvironment.salmanMobileEnv:
        return _salmanMobileUrl;
      case SupabaseEnvironment.inamKhattakEnv:
        return _inamKhattakUrl;
    }
  }

  static String get anonKey {
    switch (currentEnv) {
      case SupabaseEnvironment.ibrahimEnv:
        return _ibrahimAnonKey;
      case SupabaseEnvironment.shahNadirEnv:
        return _shahNadirAnonKey;
      case SupabaseEnvironment.defaultEnv:
        return _defaultAnonKey;
      case SupabaseEnvironment.najidEnv:
        return _nijadAnonKey;
      case SupabaseEnvironment.greenfieldEnv:
        return _greenfieldAnonKey;
      case SupabaseEnvironment.masterAutosBannuEnv:
        return _masterAutosBannuAnonKey;
      case SupabaseEnvironment.khanbazEnv:
        return _khanbazAnonKey;
      case SupabaseEnvironment.sufyanAndBrothersEnv:
        return _sufyanAndBrothersAnonKey;
      case SupabaseEnvironment.clientTestEnv:
        return _clientTestAnonKey;
      case SupabaseEnvironment.internalTestingEnv:
        return _internalTestingAnonKey;
      case SupabaseEnvironment.razaAndAhmadEnv:
        return _razaAndAhmadAnonKey;
      case SupabaseEnvironment.salmanMobileEnv:
        return _salmanMobileAnonKey;
      case SupabaseEnvironment.inamKhattakEnv:
        return _inamKhattakAnonKey;
    }
  }

  static String get supabaseUrl => url;
  static String get supabasePublishableKey => anonKey;

  static Future<void> initialize() async {
    await _cleanCorruptedWindowsPrefsIfNeeded();
    try {
      await Supabase.initialize(url: url, anonKey: anonKey);
      AppLogger.i('Supabase initialized successfully');
    } catch (e) {
      AppLogger.e('Supabase initialization failed: $e', e);
    }
  }

  /// Removes a corrupted or NUL-filled `shared_preferences.json` on Windows
  /// so `shared_preferences` can recreate it and persist Supabase auth sessions.
  static Future<void> _cleanCorruptedWindowsPrefsIfNeeded() async {
    if (!Platform.isWindows) return;
    try {
      final supportDir = await getApplicationSupportDirectory();
      final prefsFile = File(p.join(supportDir.path, 'shared_preferences.json'));
      if (!await prefsFile.exists()) return;

      final bytes = await prefsFile.readAsBytes();
      bool isCorrupted = bytes.isEmpty || bytes.contains(0);
      if (!isCorrupted) {
        try {
          final decoded = jsonDecode(utf8.decode(bytes));
          if (decoded is! Map) {
            isCorrupted = true;
          }
        } catch (_) {
          isCorrupted = true;
        }
      }

      if (isCorrupted) {
        await prefsFile.delete();
        AppLogger.w('Removed corrupted Windows shared_preferences.json at ${prefsFile.path}');
      }
    } catch (e) {
      AppLogger.w('Failed to validate Windows shared_preferences.json: $e');
    }
  }

  static String get ownerName {
    switch (currentEnv) {
      case SupabaseEnvironment.ibrahimEnv:
        return 'Ibrahim';
      case SupabaseEnvironment.shahNadirEnv:
        return 'Shah Nadir';
      case SupabaseEnvironment.najidEnv:
        return 'Najid';
      case SupabaseEnvironment.masterAutosBannuEnv:
        return 'Master Autos Bannu';
      case SupabaseEnvironment.khanbazEnv:
        return 'Khanbaz';
      case SupabaseEnvironment.sufyanAndBrothersEnv:
        return 'Sufyan and Brothers';
      case SupabaseEnvironment.greenfieldEnv:
        return 'Greenfield Energy';
      case SupabaseEnvironment.clientTestEnv:
        return 'Client Test';
      case SupabaseEnvironment.internalTestingEnv:
        return 'Internal Testing';
      case SupabaseEnvironment.razaAndAhmadEnv:
        return 'Raza and Ahmad';
      case SupabaseEnvironment.salmanMobileEnv:
        return 'Salman Mobile';
      case SupabaseEnvironment.inamKhattakEnv:
        return 'Inam Khattak';
      case SupabaseEnvironment.defaultEnv:
        return 'Admin';
    }
  }
}

