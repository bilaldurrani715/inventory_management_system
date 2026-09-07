import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/config/supabase_config.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import 'package:inventory_management_system/l10n/app_localizations.dart';

const bool kAllowMultipleBusinesses = true;
const bool kAllowDirectSale = false;
const bool kAllowReserveStock = false;
const bool kAllowUnitConversion = false;

class Sidebar extends StatefulWidget {
  final String activeRoute;

  const Sidebar({super.key, required this.activeRoute});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  late final ScrollController _menuScrollCtrl;
  Timer? _syncTimer;
  final syncService = CloudSyncService();
  int? _activeBusinessId;
  List<Map<String, dynamic>> _businesses = [];
  bool _isSuperAdmin = true;
  String _userRole = 'SUPER_ADMIN';

  Map<String, dynamic>? _activeUser;

  @override
  void initState() {
    super.initState();
    _menuScrollCtrl = ScrollController();

    // Check sync status every 30 seconds
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      syncService.checkStatus();
      UserDao.forceLockIfBlocked();
    });
    // Auto-reload businesses when sync finishes
    syncService.syncFinishedTrigger.addListener(_loadBusinesses);
    // Initial check
    syncService.checkStatus();
    _loadBusinesses();
  }

  Future<void> _loadBusinesses() async {
    if (await UserDao.forceLockIfBlocked()) return;

    _activeUser = await UserDao.getActiveUserRow();
    _userRole = await UserDao.getUserRole();
    _activeBusinessId = await UserDao.getActiveBusinessId();
    _isSuperAdmin = await UserDao.isSuperAdmin();

    if (!_isSuperAdmin) {
      final assignedId = await UserDao.getAssignedBusinessId();
      if (assignedId != null) {
        _activeBusinessId = assignedId;
        await UserDao.setActiveBusinessId(assignedId);
      }
    }

    _businesses = await UserDao.getAllBusinesses();
    if (mounted) setState(() {});
  }

  Future<void> _showAddBusinessDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add New Business'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Business Name'),
            validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            child: const Text('Create'),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final user = Supabase.instance.client.auth.currentUser;
              if (user == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Not logged into cloud')),
                );
                return;
              }

              final db = await DatabaseHelper.instance.database;
              final now = DateTime.now().toIso8601String();

              final newId = await db.insert('businesses', {
                'user_id': user.id,
                'name': nameCtrl.text.trim(),
                'created_at': now,
                'uuid': const Uuid().v4(),
                'updated_at': now,
                'is_synced': 0,
              });

              await UserDao.setActiveBusinessId(newId);

              if (context.mounted) {
                Navigator.pop(context);
                Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _menuScrollCtrl.dispose();
    _syncTimer?.cancel();
    syncService.syncFinishedTrigger.removeListener(_loadBusinesses);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),

          /// ================= ACCOUNT ROLE TAG =================
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _userRole == 'SUPER_ADMIN'
                  ? const Color(0xFF4F46E5).withValues(alpha: 0.08)
                  : _userRole == 'BRANCH_ADMIN'
                      ? const Color(0xFF0284C7).withValues(alpha: 0.08)
                      : const Color(0xFF059669).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _userRole == 'SUPER_ADMIN'
                    ? const Color(0xFF4F46E5).withValues(alpha: 0.3)
                    : _userRole == 'BRANCH_ADMIN'
                        ? const Color(0xFF0284C7).withValues(alpha: 0.3)
                        : const Color(0xFF059669).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _userRole == 'SUPER_ADMIN'
                      ? Icons.admin_panel_settings
                      : _userRole == 'BRANCH_ADMIN'
                          ? Icons.business_center
                          : Icons.badge,
                  size: 20,
                  color: _userRole == 'SUPER_ADMIN'
                      ? const Color(0xFF4F46E5)
                      : _userRole == 'BRANCH_ADMIN'
                          ? const Color(0xFF0284C7)
                          : const Color(0xFF059669),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _userRole == 'SUPER_ADMIN'
                            ? 'SUPER ADMIN'
                            : _userRole == 'BRANCH_ADMIN'
                                ? 'BRANCH ADMIN'
                                : 'SALESMAN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: _userRole == 'SUPER_ADMIN'
                              ? const Color(0xFF4F46E5)
                              : _userRole == 'BRANCH_ADMIN'
                                  ? const Color(0xFF0284C7)
                                  : const Color(0xFF059669),
                        ),
                      ),
                      Text(
                        (_activeUser?['name'] ?? _activeUser?['email'] ?? 'Active Account').toString(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          /// ================= HEADER (BUSINESS) =================
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: _businesses.isEmpty
                ? const CircularProgressIndicator()
                : _userRole == 'SALESMAN'
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.storefront,
                              color: Color(0xFF1152D4),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _businesses.any((b) => b['id'] == _activeBusinessId)
                                    ? (_businesses.firstWhere((b) => b['id'] == _activeBusinessId)['name'] as String)
                                    : (_businesses.first['name'] as String),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      )
                    : DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          isExpanded: true,
                          value:
                              _businesses.any((b) => b['id'] == _activeBusinessId)
                              ? _activeBusinessId
                              : _businesses.first['id'] as int,
                          icon: _isSuperAdmin 
                              ? const Icon(
                                  Icons.swap_vert,
                                  color: Color(0xFF1152D4),
                                )
                              : const SizedBox.shrink(),
                          items: [
                            ..._businesses.map((b) {
                              return DropdownMenuItem<int>(
                                value: b['id'] as int,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.storefront,
                                      color: Color(0xFF1152D4),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        b['name'] as String,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            if (kAllowMultipleBusinesses && _isSuperAdmin)
                              DropdownMenuItem<int>(
                                value: -1,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.add_business,
                                      color: Color(0xFF1152D4),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        loc?.addNewBusiness ?? 'Add New Business',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Color(0xFF1152D4),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          onChanged: !_isSuperAdmin ? null : (newId) async {
                            if (newId == -1) {
                              _showAddBusinessDialog(context);
                            } else if (newId != null &&
                                newId != _activeBusinessId) {
                              await UserDao.setActiveBusinessId(newId);
                              if (context.mounted) {
                                Navigator.pushReplacementNamed(
                                  context,
                                  AppRoutes.dashboard,
                                );
                              }
                            }
                          },
                        ),
                      ),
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
                      title: loc?.dashboard ?? 'Dashboard',
                      route: AppRoutes.dashboard,
                    ),
                    if (_userRole != 'SALESMAN')
                      _navItem(
                        context,
                        icon: Icons.inventory_2,
                        title: loc?.products ?? 'Products',
                        route: AppRoutes.products,
                      ),
                    _navItem(
                      context,
                      icon: Icons.group,
                      title: loc?.parties ?? 'Parties',
                      route: AppRoutes.parties,
                    ),
                    if (InvoiceTemplateConfig.showInvestors && _userRole != 'SALESMAN')
                      _navItem(
                        context,
                        icon: Icons.monetization_on,
                        title: 'Investors',
                        route: AppRoutes.investors,
                      ),
                    _navItem(
                      context,
                      icon: Icons.add_circle,
                      title: loc?.newTransaction ?? 'New Transaction',
                      route: AppRoutes.transaction,
                    ),

                    if (InvoiceTemplateConfig.showSalesmanInInvoice && _userRole != 'SALESMAN')
                      _navItem(
                        context,
                        icon: Icons.badge,
                        title: loc?.salesman ?? 'Salesman Tracking',
                        route: AppRoutes.salesmen,
                      ),

                    _navItem(
                      context,
                      icon: Icons.receipt_long,
                      title: loc?.expenses ?? 'Expenses',
                      route: AppRoutes.expenses,
                    ),

                    if (_userRole != 'SALESMAN')
                      _navItem(
                        context,
                        icon: Icons.receipt,
                        title: loc?.customQuotation ?? 'Custom Quotation',
                        route: AppRoutes.quotation,
                      ),

                    if (_userRole != 'SALESMAN') ...[
                      const Divider(height: 24),

                      _navItem(
                        context,
                        icon: Icons.payments,
                        title: loc?.cashBook ?? 'Cash Book',
                        route: AppRoutes.cashBook,
                      ),

                      _navItem(
                        context,
                        icon: Icons.account_balance,
                        title: 'Bank Accounts',
                        route: AppRoutes.bankAccounts,
                      ),

                      if (InvoiceTemplateConfig.showQarza)
                        _navItem(
                          context,
                          icon: Icons.handshake_outlined,
                          title: 'Qarza (قرضہ مینجمنٹ)',
                          route: AppRoutes.qarzaHome,
                        ),

                      if (kAllowDirectSale)
                        _navItem(
                          context,
                          icon: Icons.local_shipping_outlined,
                          title: loc?.directSales ?? 'Direct Sales',
                          route: AppRoutes.directSales,
                        ),

                      if (kAllowReserveStock)
                        _navItem(
                          context,
                          icon: Icons.lock_outline,
                          title: loc?.reservedStock ?? 'Reserved Stock',
                          route: AppRoutes.reservedSales,
                        ),

                      _navItem(
                        context,
                        icon: Icons.bar_chart,
                        title: loc?.reports ?? 'Reports',
                        route: AppRoutes.reports,
                      ),
                    ],
                    if (_userRole == 'SUPER_ADMIN' || _userRole == 'BRANCH_ADMIN')
                      _navItem(
                        context,
                        icon: Icons.people_outline,
                        title: 'Staff Management',
                        route: AppRoutes.staff,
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
            title: loc?.settings ?? 'Settings',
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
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
                                    valueColor: AlwaysStoppedAnimation(
                                      Colors.blue,
                                    ),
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
                            valueColor: const AlwaysStoppedAnimation(
                              Colors.blue,
                            ),
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(progress * 100).toInt()}% completed',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.blue.withAlpha(200),
                          ),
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
