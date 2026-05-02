import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class SupabaseConfig {
  static const String url = 'https://abyseetipkrwtsecuygt.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFieXNlZXRpcGtyd3RzZWN1eWd0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzU3MTczNjUsImV4cCI6MjA5MTI5MzM2NX0.sgdUm5A9vYgbbtE7FSbyCad3Dc_psAe0RRNDGE_6kdg';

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
