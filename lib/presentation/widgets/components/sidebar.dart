import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'dart:async';

class Sidebar extends StatefulWidget {
  final String activeRoute;

  const Sidebar({
    super.key,
    required this.activeRoute,
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  late final ScrollController _menuScrollCtrl;
  Timer? _syncTimer;
  final syncService = CloudSyncService();

  @override
  void initState() {
    super.initState();
    _menuScrollCtrl = ScrollController();
    
    // Check sync status every 30 seconds
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      syncService.checkStatus();
    });
    // Initial check
    syncService.checkStatus();
  }

  @override
  void dispose() {
    _menuScrollCtrl.dispose();
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<String> _getBusinessName() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('businesses', limit: 1);
    return res.isNotEmpty ? res.first['name'] as String : 'My Business';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),

          /// ================= HEADER (FIXED) =================
          FutureBuilder<String>(
            future: _getBusinessName(),
            builder: (context, snapshot) {
              return ListTile(
                leading: const Icon(
                  Icons.storefront,
                  color: Color(0xFF1152D4),
                ),
                title: Text(
                  snapshot.data ?? 'Loading...',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: const Text('Inventory System'),
              );
            },
          ),

          const Divider(height: 1),

          /// ================= MENU (SCROLLABLE) =================
          Expanded(
            child: Scrollbar(
              controller: _menuScrollCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _menuScrollCtrl,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    _navItem(
                      context,
                      icon: Icons.dashboard,
                      title: 'Dashboard',
                      route: AppRoutes.dashboard,
                    ),
                    _navItem(
                      context,
                      icon: Icons.inventory_2,
                      title: 'Products',
                      route: AppRoutes.products,
                    ),
                    _navItem(
                      context,
                      icon: Icons.group,
                      title: 'Parties',
                      route: AppRoutes.parties,
                    ),
                    _navItem(
                      context,
                      icon: Icons.add_circle,
                      title: 'New Transaction',
                      route: AppRoutes.transaction,
                    ),

                    const Divider(height: 24),

                    _navItem(
                      context,
                      icon: Icons.payments,
                      title: 'Cash Book',
                      route: AppRoutes.cashBook,
                    ),

                    _navItem(
                      context,
                      icon: Icons.local_shipping_outlined,
                      title: 'Direct Sales',
                      route: AppRoutes.directSales,
                    ),

                    _navItem(
                      context,
                      icon: Icons.lock_outline,
                      title: 'Reserved Stock',
                      route: AppRoutes.reservedSales,
                    ),


                    _navItem(
                      context,
                      icon: Icons.receipt_long,
                      title: 'Expenses',
                      route: AppRoutes.expenses,
                    ),
                    _navItem(
                      context,
                      icon: Icons.bar_chart,
                      title: 'Reports',
                      route: AppRoutes.reports,
                    ),
                  ],
                ),
              ),
            ),
          ),

          /// ================= FOOTER (FIXED) =================
          const Divider(height: 1),

          _navItem(
            context,
            icon: Icons.settings,
            title: 'Settings',
            route: AppRoutes.settings,
          ),
          const Divider(height: 1),
          _CloudStatusWidget(syncService: syncService),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  /// =========================
  /// NAV ITEM
  /// =========================
  Widget _navItem(
      BuildContext context, {
        required IconData icon,
        required String title,
        required String route,
        bool enabled = true,
      }) {
    final bool isActive = route == widget.activeRoute;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF1152D4).withValues(alpha: 0.1) : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          icon,
          color: enabled
              ? (isActive ? const Color(0xFF1152D4) : Colors.black54)
              : Colors.grey,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: enabled
                ? (isActive ? const Color(0xFF1152D4) : Colors.black87)
                : Colors.grey,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        enabled: enabled,
        onTap: enabled && route.isNotEmpty
            ? () {
          if (!isActive) {
            Navigator.pushReplacementNamed(context, route);
          }
        }
            : null,
      ),
    );
  }
}

class _CloudStatusWidget extends StatelessWidget {
  final CloudSyncService syncService;
  const _CloudStatusWidget({required this.syncService});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncState>(
      valueListenable: syncService.state,
      builder: (context, state, child) {
        return ValueListenableBuilder<double>(
          valueListenable: syncService.progress,
          builder: (context, progress, child) {
            return ValueListenableBuilder<String>(
              valueListenable: syncService.currentAction,
              builder: (context, action, child) {
                Color color;
                IconData icon;
                String label;
                bool isSyncing = state == SyncState.syncing;

                switch (state) {
                  case SyncState.syncing:
                    color = Colors.blue;
                    icon = Icons.sync;
                    label = action.isNotEmpty ? action : 'Syncing...';
                    break;
                  case SyncState.pending:
                    color = Colors.orange;
                    icon = Icons.cloud_upload_outlined;
                    label = 'Changes Pending';
                    break;
                  case SyncState.error:
                    color = Colors.red;
                    icon = Icons.sync_problem;
                    label = 'Sync Error';
                    break;
                  case SyncState.idle:
                    color = Colors.green;
                    icon = Icons.cloud_done_outlined;
                    label = 'Cloud Backed Up';
                    break;
                }

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          isSyncing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(Colors.blue),
                                  ),
                                )
                              : Icon(icon, color: color, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: color.withValues(alpha: 0.8),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (isSyncing) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: Colors.blue.withValues(alpha: 0.1),
                            valueColor: const AlwaysStoppedAnimation(Colors.blue),
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(progress * 100).toInt()}% completed',
                          style: TextStyle(fontSize: 10, color: Colors.blue.withAlpha(200)),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
