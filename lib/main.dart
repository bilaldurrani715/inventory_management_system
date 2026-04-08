import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_theme.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:window_manager/window_manager.dart';
import 'package:workmanager/workmanager.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/config/supabase_config.dart';

// 🔥 TOP-LEVEL CALLBACK DISPATCHER FOR BACKGROUND TASKS
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    debugPrint('Native: Background task started: $task');
    
    try {
      // 1. Initialize Supabase in the background isolate
      await SupabaseConfig.initialize();

      // 2. Perform Sync
      await CloudSyncService().sync();
      
      debugPrint('Native: Background sync completed successfully');
      return Future.value(true);
    } catch (err) {
      debugPrint('Native: Background sync failed: $err');
      return Future.value(false);
    }
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 💻 DESKTOP INITIALIZATION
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

  // 📱 MOBILE BACKGROUND TASK INITIALIZATION
  if (Platform.isAndroid || Platform.isIOS) {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: kDebugMode, // Set to false in production
    );
    
    // Register periodic sync task (every 1 hour)
    await Workmanager().registerPeriodicTask(
      'sync-task-periodic',
      'syncTask',
      frequency: const Duration(hours: 1),
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  // ☁️ INITIALIZE SUPABASE
  await SupabaseConfig.initialize();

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
