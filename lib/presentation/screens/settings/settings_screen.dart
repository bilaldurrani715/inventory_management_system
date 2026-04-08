import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

/* ========================= SETTINGS SCREEN ========================= */

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _businessNameCtrl = TextEditingController();
  bool loading = true;
  bool syncing = false;
  double syncProgress = 0;
  String syncStatus = '';
  int syncCount = 0;
  String? lastSync;

  @override
  void initState() {
    super.initState();
    _loadBusiness();
  }

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    super.dispose();
  }

  /* ========================= DATA ========================= */

  Future<void> _loadBusiness() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('businesses', limit: 1);

    if (res.isNotEmpty) {
      _businessNameCtrl.text = res.first['name'] as String;
      lastSync = res.first['last_sync_time'] as String?;
    }

    setState(() => loading = false);
  }

  Future<void> _saveBusiness() async {
    final name = _businessNameCtrl.text.trim();
    if (name.isEmpty) {
      _msg('Business name cannot be empty');
      return;
    }

    await DatabaseHelper.instance.updateSync(
      'businesses',
      {'name': name},
      where: 'id = 1',
    );

    _msg('Business information saved');
  }

  void _msg(String t) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t)));
  }

  /* ========================= PIN LOGIC ========================= */

  Future<String?> _getCurrentPassword() {
    return UserDao.getPassword();
  }

  Future<void> _updatePassword(String newPass) {
    return UserDao.savePassword(newPass);
  }


  Future<void> _changePasswordDialog() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _passwordField('Current Password', oldCtrl),
            const SizedBox(height: 12),
            _passwordField('New Password', newCtrl),
            const SizedBox(height: 12),
            _passwordField('Confirm New Password', confirmCtrl),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            child: const Text('Update Password'),
            onPressed: () async {
              final currentPass = await _getCurrentPassword();

              if (oldCtrl.text != currentPass) {
                _msg('Incorrect current password');
                return;
              }

              if (newCtrl.text.isEmpty) {
                _msg('Password cannot be empty');
                return;
              }

              if (newCtrl.text != confirmCtrl.text) {
                _msg('Passwords do not match');
                return;
              }

              await _updatePassword(newCtrl.text);
              if (!mounted) return;
              Navigator.pop(context);
              _msg('Password updated successfully');
            },
          ),
        ],
      ),
    );
  }

  Widget _passwordField(String label, TextEditingController ctrl) {
    return TextField(
      controller: ctrl,
      obscureText: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool showSidebar = constraints.maxWidth >= 900;

        return Scaffold(
          backgroundColor: const Color(0xFFF6F6F8),
          appBar: showSidebar
              ? null
              : AppBar(
                  title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: const Color(0xFFF6F6F8),
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.settings),
          bottomNavigationBar: showSidebar
              ? null
              : BottomNavigationBar(
                  currentIndex: 3,
                  type: BottomNavigationBarType.fixed,
                  selectedItemColor: const Color(0xFF1152D4),
                  unselectedItemColor: Colors.grey,
                  onTap: (idx) {
                    if (idx == 0) Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
                    if (idx == 1) Navigator.pushReplacementNamed(context, AppRoutes.products);
                    if (idx == 2) Navigator.pushReplacementNamed(context, AppRoutes.transaction);
                  },
                  items: const [
                    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
                    BottomNavigationBarItem(icon: Icon(Icons.inventory_2), label: 'Items'),
                    BottomNavigationBarItem(icon: Icon(Icons.add_box), label: 'New'),
                    BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
                  ],
                ),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.settings),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Header(isMobile: !showSidebar),
                                const SizedBox(height: 24),
                                _businessSection(),
                                const SizedBox(height: 24),
                                _securitySection(),
                                const SizedBox(height: 24),
                                _dataSection(),
                                const SizedBox(height: 40),
                                const _Footer(),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  /* ========================= SECTIONS ========================= */

  Widget _businessSection() => _Section(
    icon: Icons.storefront,
    title: 'Business Information',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabeledField(label: 'Store Name', controller: _businessNameCtrl),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child:
          ElevatedButton(onPressed: _saveBusiness, child: const Text('Save')),
        ),
      ],
    ),
  );

  Widget _securitySection() => _Section(
    icon: Icons.lock,
    title: 'Security',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Protect access using a secure password.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.password),
          label: const Text('Change Password'),
          onPressed: _changePasswordDialog,
        ),
      ],
    ),
  );

  Widget _dataSection() => _Section(
    icon: Icons.sync,
    title: 'Cloud Backup & Sync (Supabase)',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Synchronize your local data with the cloud. This allows you to backup your inventory and sync across multiple devices.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 8),
        if (lastSync != null)
          Text(
            'Last sync: ${lastSync!.split('T').join(' ').split('.').first}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
          ),
        const SizedBox(height: 16),
        if (syncing) ...[
          LinearProgressIndicator(value: syncProgress, borderRadius: BorderRadius.circular(10), minHeight: 8,),
          const SizedBox(height: 8),
          Text(
            '$syncStatus (${(syncProgress * 100).toInt()}%) - $syncCount records synced',
            style: const TextStyle(fontSize: 12, color: Colors.blueAccent, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: syncing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync),
              label: Text(syncing ? 'Syncing...' : 'Backup & Sync Now'),
              onPressed: syncing ? null : _syncNow,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh, color: Colors.redAccent),
              label: const Text('Force Re-sync All', style: TextStyle(color: Colors.redAccent)),
              onPressed: syncing ? null : _forceResync,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: syncing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.cloud_download),
              label: Text(syncing ? 'Downloading...' : 'Download Data from Cloud'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700, 
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: syncing ? null : _downloadNow,
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> _forceResync() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Force Re-sync?'),
        content: const Text('This will mark all local records as "unsynced" and attempt to upload everything to the cloud again. Use this if you cleared your cloud database.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Proceed', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.resetSyncStatus();
      _msg('All records marked as unsynced. Click "Backup & Sync Now" to upload.');
    }
  }

  Future<void> _syncNow() async {
    final syncService = CloudSyncService();
    if (syncService.state.value == SyncState.syncing) return;

    setState(() {
      syncing = true;
      syncProgress = 0;
      syncStatus = 'Starting...';
      syncCount = 0;
    });

    try {
      await syncService.sync(
        onProgress: (status, percentage, count) {
          if (mounted) {
            setState(() {
              syncStatus = status;
              syncProgress = percentage;
              syncCount = syncService.syncedCount.value;
            });
          }
        },
      );
      if (mounted) {
        await _loadBusiness(); // Refresh last sync time
        _msg('Synchronization completed successfully');
      }
    } catch (e) {
      debugPrint('Sync error: $e');
      if (mounted) {
        _msg('Sync failed: Check your internet connection or cloud credentials');
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Future<void> _downloadNow() async {
    final syncService = CloudSyncService();
    if (syncService.state.value == SyncState.syncing) return;

    setState(() {
      syncing = true;
      syncProgress = 0.5; // Start halfway since it's only pull
      syncStatus = 'Downloading...';
      syncCount = 0;
    });

    try {
      await syncService.pullChanges(
        forceFullDownload: true,
        onProgress: (table, idx, total, count) {
          if (mounted) {
            setState(() {
              syncStatus = 'Downloading $table...';
              syncProgress = (idx / total);
              syncCount = count;
            });
          }
        },
      );
      if (mounted) {
        await _loadBusiness(); // Refresh last sync time
        _msg('Data downloaded successfully');
      }
    } catch (e) {
      debugPrint('Sync error: $e');
      if (mounted) {
        _msg('Download failed: Check your internet connection or cloud credentials');
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }
}

/* ========================= SHARED UI ========================= */

class _Header extends StatelessWidget {
  final bool isMobile;
  const _Header({required this.isMobile});

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text('Settings', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text('Business, security & data management', style: TextStyle(color: Colors.black54)),
      ],
    );

    final logo = Column(
      children: [
        Image.asset('assets/logo/Web-Black-Logo.png', scale: 20),
        const Text(
          'Developed by Jabiru Labs',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1152D4),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          const SizedBox(height: 24),
          Center(child: logo),
        ],
      );
    }

    return Row(
      children: [
        title,
        const Spacer(),
        logo,
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _Section({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF1152D4)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _LabeledField({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        Divider(),
        SizedBox(height: 12),
        Text(
          'Offline Inventory System',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        SizedBox(height: 4),
        Text(
          'Developed by Jabiru Labs',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1152D4),
          ),
        ),
      ],
    );
  }
}

