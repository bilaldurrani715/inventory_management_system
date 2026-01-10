import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'database/database_helper.dart'; // or your root widget

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // 🔥 AWAIT DATABASE HERE
  final database = await DatabaseHelper.instance.database;

  runApp(
    InventoryApp(database: database),
  );
}



class InventoryApp extends StatelessWidget {
  final Database database;

  const InventoryApp({
    super.key,
    required this.database,
  });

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

