import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:window_manager/window_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    
    await windowManager.ensureInitialized();
    WindowOptions windowOptions = const WindowOptions(
      size: Size(1280, 720),
      center: true,
      skipTaskbar: false,
      title: 'Inventory Management System',
    );
    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // ☁️ INITIALIZE SUPABASE (Use your actual URL and Anon Key)
  try {
    await Supabase.initialize(
      url: 'https://csvurtjvfolyugdnznmw.supabase.co',
      anonKey:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNzdnVydGp2Zm9seXVnZG56bm13Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQzNjYzODEsImV4cCI6MjA4OTk0MjM4MX0.mPOn14PjvdJxTEDKiEQIToLJxCp1kn68AH4afZPc88I', // 🔥 Replace with your actual Anon Key
    );
  } catch (e) {
    debugPrint('Supabase initialization failed: $e');
  }

  // 🔥 AWAIT DATABASE HERE
  final database = await DatabaseHelper.instance.database;

  runApp(InventoryApp(database: database));
}

class InventoryApp extends StatelessWidget {
  final Database database;

  const InventoryApp({super.key, required this.database});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Inventory Management System',
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.login,
      routes: AppRoutes.routes,
      onGenerateRoute: (settings) =>
          AppRoutes.onGenerateRoute(settings, database),
    );
  }
}
