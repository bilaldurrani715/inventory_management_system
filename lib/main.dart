import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/theme/app_theme.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:window_manager/window_manager.dart';
import 'package:workmanager/workmanager.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/config/supabase_config.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/services/app_control_service.dart';
import 'package:inventory_management_system/presentation/widgets/app_control_barrier.dart';

// 🔥 TOP-LEVEL CALLBACK DISPATCHER FOR BACKGROUND TASKS
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:provider/provider.dart';
import 'package:inventory_management_system/providers/locale_provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    AppLogger.i('Native: Background task started: $task');

    try {
      // 1. Initialize Supabase in the background isolate
      await SupabaseConfig.initialize();

      // 2. Perform Sync
      await CloudSyncService().sync();

      AppLogger.i('Native: Background sync completed successfully');
      return Future.value(true);
    } catch (err) {
      AppLogger.e('Native: Background sync failed: $err', err);
      return Future.value(false);
    }
  });
}

void _installDesktopKeyboardStateGuard() {
  final Set<int> trackedPressedKeys = <int>{
    for (final k in HardwareKeyboard.instance.physicalKeysPressed) k.usbHidUsage,
  };

  Future<void> resyncKeyboard() async {
    try {
      await HardwareKeyboard.instance.syncKeyboardState();
    } catch (_) {}
    trackedPressedKeys
      ..clear()
      ..addAll(
        HardwareKeyboard.instance.physicalKeysPressed.map((k) => k.usbHidUsage),
      );
  }

  final prevOnKeyData = WidgetsBinding.instance.platformDispatcher.onKeyData;
  if (prevOnKeyData != null) {
    WidgetsBinding.instance.platformDispatcher.onKeyData = (ui.KeyData data) {
      if (data.physical != 0) {
        final physicalKey = PhysicalKeyboardKey(data.physical);
        final isKnownPressed = trackedPressedKeys.contains(data.physical) ||
            HardwareKeyboard.instance.physicalKeysPressed.contains(physicalKey);

        if (data.type == ui.KeyEventType.down) {
          if (isKnownPressed) {
            // Release stale key state missed across Hot Restart or window focus switch
            prevOnKeyData(
              ui.KeyData(
                timeStamp: data.timeStamp,
                type: ui.KeyEventType.up,
                physical: data.physical,
                logical: data.logical,
                character: null,
                synthesized: true,
              ),
            );
          }
          trackedPressedKeys.add(data.physical);
        } else if (data.type == ui.KeyEventType.up) {
          trackedPressedKeys.remove(data.physical);
          if (!isKnownPressed) {
            return false;
          }
        } else if (data.type == ui.KeyEventType.repeat) {
          if (!isKnownPressed) {
            return false;
          }
        }
      }
      return prevOnKeyData(data);
    };
  }

  AppLifecycleListener(
    onResume: resyncKeyboard,
    onInactive: resyncKeyboard,
    onHide: resyncKeyboard,
  );
  unawaited(resyncKeyboard());
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 💻 DESKTOP INITIALIZATION
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    try {
      _installDesktopKeyboardStateGuard();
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
    } catch (e) {
      AppLogger.e('Desktop windowManager error: $e', e);
    }
  }

  // 📱 MOBILE BACKGROUND TASK INITIALIZATION
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Workmanager().initialize(callbackDispatcher);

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
    } catch (e) {
      AppLogger.e('Workmanager init error (non-fatal): $e', e);
    }

    try {
      // Configure system UI overlays for mobile so status bar and navigation bar icons remain visible
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      );
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
      );
    } catch (e) {
      AppLogger.e('SystemChrome error: $e', e);
    }
  }

  // ☁️ INITIALIZE SUPABASE
  try {
    await SupabaseConfig.initialize();
  } catch (e) {
    AppLogger.e('SupabaseConfig error: $e', e);
  }

  // 🔥 AWAIT DATABASE HERE
  final database = await DatabaseHelper.instance.database;

  // 📡 SETUP CONNECTIVITY LISTENER FOR AUTO-SYNC
  try {
    bool isInitialConnectivityEvent = true;
    bool wasOffline = false;
    Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final isOnline = results.contains(ConnectivityResult.mobile) ||
          results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);

      if (isInitialConnectivityEvent) {
        isInitialConnectivityEvent = false;
        wasOffline = !isOnline;
        return;
      }

      if (isOnline && wasOffline) {
        wasOffline = false;
        AppLogger.i('Network Restored: Scheduling Auto-Sync');
        Future.delayed(const Duration(seconds: 3), () {
          CloudSyncService().sync().catchError((e) {
            AppLogger.e('Auto-Sync failed', e);
          });
        });
      } else if (!isOnline) {
        wasOffline = true;
      }
    });
  } catch (e) {
    AppLogger.e('Connectivity listener error: $e', e);
  }

  // 🛡️ START SECURITY WATCHER FOR REAL-TIME BLOCK/UNBLOCK
  try {
    UserDao.startSecurityWatcher();
  } catch (e) {
    AppLogger.e('Security watcher startup error: $e', e);
  }

  // 🛑 INITIALIZE REMOTE APP CONTROL / KILL SWITCH
  try {
    await AppControlService.instance.initialize();
  } catch (e) {
    AppLogger.e('AppControlService startup error: $e', e);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
      ],
      child: InventoryApp(database: database),
    ),
  );
}

class InventoryApp extends StatelessWidget {
  final Database database;

  const InventoryApp({super.key, required this.database});

  @override
  Widget build(BuildContext context) {
    final localeProvider = Provider.of<LocaleProvider>(context);

    return MaterialApp(
      navigatorKey: AppRoutes.navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Inventory Management System',
      theme: AppTheme.lightThemeForLocale(localeProvider.locale),
      color: AppColors.primary,
      locale: localeProvider.locale,
      builder: (context, child) {
        Widget content = child!;
        if (Platform.isAndroid || Platform.isIOS) {
          content = ColoredBox(
            color: AppColors.background,
            child: SafeArea(
              top: true,
              bottom: true,
              left: true,
              right: true,
              child: content,
            ),
          );
        }
        return Directionality(
          textDirection: TextDirection.ltr,
          child: AppControlBarrier(child: content),
        );
      },
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('ur'),
      ],
      initialRoute: AppRoutes.login,
      onGenerateRoute: (settings) =>
          AppRoutes.onGenerateRoute(settings, database),
    );
  }
}
