import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class SupabaseConfig {
  static const String url = 'https://csvurtjvfolyugdnznmw.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNzdnVydGp2Zm9seXVnZG56bm13Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQzNjYzODEsImV4cCI6MjA4OTk0MjM4MX0.mPOn14PjvdJxTEDKiEQIToLJxCp1kn68AH4afZPc88I';

  static Future<void> initialize() async {
    try {
      await Supabase.initialize(
        url: url,
        anonKey: anonKey,
      );
      debugPrint('Supabase initialized successfully');
    } catch (e) {
      debugPrint('Supabase initialization failed: $e');
    }
  }
}
