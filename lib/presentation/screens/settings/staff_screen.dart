import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  bool _loading = true;
  String _userRole = 'SUPER_ADMIN';
  int? _activeBusinessId;
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _businesses = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    CloudSyncService().syncFinishedTrigger.addListener(_loadData);
  }

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadData);
    super.dispose();
  }


  Future<void> _loadData() async {
    setState(() => _loading = true);
    final db = await DatabaseHelper.instance.database;

    _userRole = await UserDao.getUserRole();
    _activeBusinessId = await UserDao.getActiveBusinessId();
    _businesses = await UserDao.getAllBusinesses();

    // Query staff
    if (_userRole == 'SUPER_ADMIN') {
      // Super Admin sees all staff
      _staff = await db.query('users', where: 'is_deleted = 0', orderBy: 'id DESC');
    } else {
      // Branch Admin only sees staff assigned to their business branch
      _staff = await db.query(
        'users',
        where: 'assigned_business_id = ? AND is_deleted = 0',
        whereArgs: [_activeBusinessId],
        orderBy: 'id DESC',
      );
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _showAddStaffDialog() async {
    final loc = AppLocalizations.of(context);
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final secretPassCtrl = TextEditingController();

    String selectedRole = 'SALESMAN';
    int? selectedBusinessId = _userRole == 'SUPER_ADMIN'
        ? (_activeBusinessId ?? (_businesses.isNotEmpty ? _businesses.first['id'] as int : null))
        : _activeBusinessId;
    bool obscurePassword = true;
    bool isSubmitting = false;

    try {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(
                  AppLocalizations.of(context)?.addStaffMember ?? 'Add Staff Member',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppTextField(
                          controller: nameCtrl,
                          label: AppLocalizations.of(context)?.name ?? 'Name',
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: emailCtrl,
                          label: AppLocalizations.of(context)?.email ?? 'Email',
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Required';
                            if (!v.contains('@')) return 'Enter a valid email';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: phoneCtrl,
                          label: AppLocalizations.of(context)?.phone ?? 'Phone',
                          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: passwordCtrl,
                          obscureText: obscurePassword,
                          decoration: InputDecoration(
                            labelText: loc?.loginPassword ?? 'Login Password',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: Colors.grey,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  obscurePassword = !obscurePassword;
                                });
                              },
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Password is required';
                            if (v.trim().length < 6) return 'Password must be at least 6 characters';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: secretPassCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: loc?.secretCodeOptional ?? 'Secret Code (Optional, for Edit/Delete actions)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Role selection dropdown
                        DropdownButtonFormField<String>(
                          initialValue: selectedRole,
                          decoration: InputDecoration(labelText: loc?.role ?? 'Role', border: const OutlineInputBorder()),
                          items: [
                            DropdownMenuItem(value: 'BRANCH_ADMIN', child: Text(AppLocalizations.of(context)?.branchAdmin ?? 'Branch Admin')),
                            DropdownMenuItem(value: 'SALESMAN', child: Text(AppLocalizations.of(context)?.salesman ?? 'Salesman')),
                            if (_userRole == 'SUPER_ADMIN')
                              DropdownMenuItem(value: 'SUPER_ADMIN', child: Text(loc?.superAdmin ?? 'Super Admin')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedRole = val);
                            }
                          },
                        ),
                        const SizedBox(height: 16),

                        // Business dropdown (visible only to Super Admin)
                        if (_userRole == 'SUPER_ADMIN')
                          DropdownButtonFormField<int?>(
                            initialValue: selectedBusinessId,
                            decoration: InputDecoration(labelText: loc?.assignBranchBusiness ?? 'Assign Branch/Business', border: const OutlineInputBorder()),
                            items: [
                              DropdownMenuItem(value: null, child: Text(AppLocalizations.of(context)?.allBranchesSuperAdmin ?? 'All Branches (Super Admin)')),
                              ..._businesses.map((b) {
                                return DropdownMenuItem(
                                  value: b['id'] as int,
                                  child: Text(b['name'] as String),
                                );
                              }),
                            ],
                            onChanged: (val) {
                              setDialogState(() => selectedBusinessId = val);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting ? null : () => Navigator.pop(context),
                    child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1152D4),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;

                            setDialogState(() => isSubmitting = true);

                            final now = DateTime.now().toIso8601String();
                            final assignedId = selectedRole == 'SUPER_ADMIN'
                                ? null
                                : (selectedBusinessId ?? _activeBusinessId ?? (_businesses.isNotEmpty ? _businesses.first['id'] as int : null));
                            final email = emailCtrl.text.trim();
                            final password = passwordCtrl.text.trim();
                            final name = nameCtrl.text.trim();
                            final phone = phoneCtrl.text.trim();
                            final secretCode = secretPassCtrl.text.trim();

                            String userUuid;

                            try {
                              // Provision user in Supabase Auth (via secure RPC or fallback auth.signUp)
                              userUuid = await UserDao.createStaffAuthUser(
                                email: email,
                                password: password,
                                name: name,
                                phone: phone,
                                role: selectedRole,
                              );
                            } catch (e) {
                              AppLogger.e('Supabase Auth provisioning failed: $e');
                              setDialogState(() => isSubmitting = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to create login account in Supabase Auth: $e'),
                                    backgroundColor: Colors.red,
                                    duration: const Duration(seconds: 5),
                                  ),
                                );
                              }
                              return;
                            }

                            // Save to local database
                            await DatabaseHelper.instance.insertSync('users', {
                              'name': name,
                              'email': email,
                              'phone': phone,
                              'role': selectedRole,
                              'assigned_business_id': assignedId,
                              'is_blocked': 0,
                              'secret_password': secretCode.isNotEmpty ? secretCode : null,
                              'uuid': userUuid,
                              'created_at': now,
                            });

                            // 🔒 Automatically ensure Role-Based Access is enabled & saved so it never auto-disables
                            InvoiceTemplateConfig.enableRoleBasedAccess = true;
                            if (_activeBusinessId != null) {
                              await BusinessSettingsDao.toggleFeature(
                                _activeBusinessId!,
                                'enable_role_based_access',
                                true,
                              );
                            }

                            // Push to cloud in background
                            CloudSyncService().pushChanges();

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            _loadData();

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${loc?.staffMember ?? "Staff member"} "$name" ${loc?.addedSuccessfully ?? "added successfully!"}'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(AppLocalizations.of(context)?.add ?? 'Add'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameCtrl.dispose();
        emailCtrl.dispose();
        phoneCtrl.dispose();
        passwordCtrl.dispose();
      });
    }
  }

  Future<void> _showChangePasswordDialog(Map<String, dynamic> member) async {
    final loc = AppLocalizations.of(context);
    final formKey = GlobalKey<FormState>();
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscurePass = true;
    bool isSubmitting = false;

    try {
      await showDialog(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text('${loc?.changePassword ?? "Change Password"} (${member['name'] ?? ""})'),
                content: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: passCtrl,
                        obscureText: obscurePass,
                        decoration: InputDecoration(
                          labelText: loc?.newPassword ?? 'New Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(obscurePass ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setDialogState(() => obscurePass = !obscurePass),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (v.trim().length < 6) return 'Minimum 6 characters required';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmCtrl,
                        obscureText: obscurePass,
                        decoration: InputDecoration(labelText: loc?.confirmPassword ?? 'Confirm Password', border: const OutlineInputBorder()),
                        validator: (v) {
                          if (v != passCtrl.text) return 'Passwords do not match';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting ? null : () => Navigator.pop(context),
                    child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1152D4),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setDialogState(() => isSubmitting = true);

                            final userUuid = member['uuid'] as String?;
                            if (userUuid == null || userUuid.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(loc?.errorUserHasNoValidCloudUuid ?? 'Error: User has no valid cloud UUID.'), backgroundColor: Colors.red),
                              );
                              Navigator.pop(context);
                              return;
                            }

                            try {
                              await UserDao.updateStaffPassword(userUuid, passCtrl.text.trim());
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Password for ${member['name']} updated successfully!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              setDialogState(() => isSubmitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${loc?.failedToUpdatePassword ?? "Failed to update password"}: $e'), backgroundColor: Colors.red),
                              );
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(loc?.updatePassword ?? 'Update Password'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        passCtrl.dispose();
        confirmCtrl.dispose();
      });
    }
  }

  Future<void> _showChangeSecretCodeDialog(Map<String, dynamic> member) async {
    final loc = AppLocalizations.of(context);
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool isSubmitting = false;

    try {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(
                  'Set Secret Code for ${member['name'] ?? 'User'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'This personal secret code is used to authorize sensitive operations like deleting/editing entries, revealing profit, and viewing secret cost prices.',
                          style: TextStyle(fontSize: 13, color: Colors.black87),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: codeCtrl,
                          obscureText: true,
                          decoration: InputDecoration(labelText: loc?.newSecretCode ?? 'New Secret Code', border: const OutlineInputBorder()),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Secret code is required';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: confirmCtrl,
                          obscureText: true,
                          decoration: InputDecoration(labelText: loc?.confirmSecretCode ?? 'Confirm Secret Code', border: const OutlineInputBorder()),
                          validator: (v) {
                            if (v != codeCtrl.text) return 'Secret codes do not match';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSubmitting ? null : () => Navigator.pop(context),
                    child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1152D4),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setDialogState(() => isSubmitting = true);

                            final id = member['id'] as int;
                            await UserDao.updateUserSecretPassword(id, codeCtrl.text.trim());
                            CloudSyncService().pushChanges();
                            _loadData();

                            if (!context.mounted) return;
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${loc?.secretCodeOptional ?? "Secret code"} (${member['name']}) ${loc?.addedSuccessfully ?? "updated successfully!"}'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          },
                    child: isSubmitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(loc?.saveSecretCode ?? 'Save Secret Code'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        codeCtrl.dispose();
        confirmCtrl.dispose();
      });
    }
  }

  Future<void> _toggleBlockStaff(Map<String, dynamic> member) async {
    final isBlocked = (member['is_blocked'] as int? ?? 0) == 1;
    final actionName = isBlocked ? 'Unblock' : 'Block';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$actionName ${member['name'] ?? 'User'}'),
        content: Text(
          isBlocked
              ? 'Are you sure you want to unblock this user? They will be able to log in again.'
              : 'Are you sure you want to block this user? They will be prevented from logging in or syncing data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isBlocked ? Colors.green : Colors.orange.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(actionName),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await UserDao.toggleBlockUser(member['id'] as int, !isBlocked);
      CloudSyncService().pushChanges();
      _loadData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${member['name']} has been ${isBlocked ? 'unblocked' : 'blocked'}.'),
            backgroundColor: isBlocked ? Colors.green : Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _deleteStaff(Map<String, dynamic> member) async {
    final loc = AppLocalizations.of(context);
    final name = member['name'] ?? 'Staff Member';
    final userUuid = member['uuid'] as String?;
    final id = member['id'] as int;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${loc?.permanentDelete ?? "Permanent Delete"} $name'),
        content: Text(
          'Are you sure you want to permanently delete "$name"? '
          'This will remove their account and credentials from the cloud and prevent them from logging in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: Text(loc?.permanentDelete ?? 'Permanent Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // 1. Delete locally from SQLite
      await DatabaseHelper.instance.deleteSync('users', where: 'id = ?', whereArgs: [id]);

      // 2. Permanently delete from Supabase Auth & cloud users table via RPC
      if (userUuid != null && userUuid.isNotEmpty) {
        await UserDao.deleteStaffUser(userUuid);
      }

      CloudSyncService().pushChanges();
      _loadData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${loc?.staffMember ?? "Staff member"} "$name" ${loc?.deletedSuccessfully ?? "has been permanently deleted"}.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final showSidebar = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      appBar: showSidebar
          ? null
          : AppBar(
              title: Text(
                AppLocalizations.of(context)?.staffManagement ?? 'Staff Management',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              elevation: 0,
            ),
      drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.staff),
      body: Row(
        children: [
          if (showSidebar) const Sidebar(activeRoute: AppRoutes.staff),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)?.staffManagement ?? 'Staff Management',
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _userRole == 'SUPER_ADMIN'
                                  ? 'Manage all user profiles, roles, and login credentials across branches.'
                                  : 'Manage staff and salesmen for your branch.',
                              style: const TextStyle(color: AppColors.textLight),
                            ),
                          ],
                        ),
                      ),
                      AppButton(
                        text: AppLocalizations.of(context)?.addStaffMember ?? 'Add Staff Member',
                        icon: Icons.person_add_alt_1,
                        onPressed: _showAddStaffDialog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _staff.isEmpty
                            ? Center(
                                child: Text(AppLocalizations.of(context)?.noStaffMembersRegisteredYet ?? 'No staff members registered yet.', style: const TextStyle(fontSize: 16)),
                              )
                            : ListView.builder(
                                itemCount: _staff.length,
                                itemBuilder: (context, index) {
                                  final member = _staff[index];
                                  final branchId = member['assigned_business_id'] as int?;
                                  final isBlocked = (member['is_blocked'] as int? ?? 0) == 1;
                                  final bool isSuperAdmin = member['role'] == 'SUPER_ADMIN';
                                  final branchName = (branchId == null || isSuperAdmin)
                                      ? 'All Branches (Super)'
                                      : _businesses.firstWhere(
                                          (b) => b['id'] == branchId,
                                          orElse: () => {'name': _businesses.isNotEmpty ? _businesses.first['name'] : 'All Branches (Super)'},
                                        )['name'];


                                  final currentUserId = Supabase.instance.client.auth.currentUser?.id;
                                  final currentUserEmail = Supabase.instance.client.auth.currentUser?.email?.toLowerCase();
                                  final memberUuid = member['uuid'] as String?;
                                  final memberEmail = (member['email'] as String?)?.toLowerCase();
                                  final isSelf = (memberUuid != null && memberUuid == currentUserId) ||
                                      (memberEmail != null && memberEmail == currentUserEmail);

                                  return AppCard(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: isBlocked
                                            ? Colors.red.shade50
                                            : member['role'] == 'SUPER_ADMIN'
                                                ? Colors.purple.shade50
                                                : member['role'] == 'BRANCH_ADMIN'
                                                    ? Colors.blue.shade50
                                                    : Colors.green.shade50,
                                        child: Icon(
                                          isBlocked
                                              ? Icons.block
                                              : member['role'] == 'SUPER_ADMIN'
                                                  ? Icons.admin_panel_settings
                                                  : member['role'] == 'BRANCH_ADMIN'
                                                      ? Icons.storefront
                                                      : Icons.point_of_sale,
                                          color: isBlocked
                                              ? Colors.red
                                              : member['role'] == 'SUPER_ADMIN'
                                                  ? Colors.purple
                                                  : member['role'] == 'BRANCH_ADMIN'
                                                      ? Colors.blue
                                                      : Colors.green,
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Text(
                                            member['name'] ?? 'No Name',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isBlocked ? Colors.red.shade100 : Colors.green.shade100,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              isBlocked ? 'Blocked' : 'Active',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: isBlocked ? Colors.red.shade900 : Colors.green.shade900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text('${loc?.email ?? "Email"}: ${member['email'] ?? "-"}  •  ${loc?.phone ?? "Phone"}: ${member['phone'] ?? "-"}'),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Role: ${member['role']}  •  Branch: $branchName',
                                            style: const TextStyle(fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                      trailing: PopupMenuButton<String>(
                                        icon: const Icon(Icons.more_vert),
                                        onSelected: (action) {
                                          if (action == 'change_password') {
                                            _showChangePasswordDialog(member);
                                          } else if (action == 'change_secret_code') {
                                            _showChangeSecretCodeDialog(member);
                                          } else if (action == 'toggle_block') {
                                            _toggleBlockStaff(member);
                                          } else if (action == 'delete') {
                                            _deleteStaff(member);
                                          }
                                        },
                                        itemBuilder: (context) => [
                                          PopupMenuItem(
                                            value: 'change_password',
                                            child: Row(
                                              children: [
                                                Icon(Icons.lock_reset, size: 20, color: Colors.blue),
                                                SizedBox(width: 8),
                                                Text(loc?.changeLoginPassword ?? 'Change Login Password'),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'change_secret_code',
                                            child: Row(
                                              children: [
                                                Icon(Icons.key, size: 20, color: Colors.indigo),
                                                SizedBox(width: 8),
                                                Text(loc?.setChangeSecretCode ?? 'Set / Change Secret Code'),
                                              ],
                                            ),
                                          ),
                                          if (!isSelf)
                                            PopupMenuItem(
                                              value: 'toggle_block',
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    isBlocked ? Icons.check_circle_outline : Icons.block,
                                                    size: 20,
                                                    color: isBlocked ? Colors.green : Colors.orange,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(isBlocked ? (loc?.unblockUser ?? 'Unblock User') : (loc?.blockUser ?? 'Block User')),
                                                ],
                                              ),
                                            ),
                                          if (!isSelf)
                                            PopupMenuItem(
                                              value: 'delete',
                                              child: Row(
                                                children: [
                                                  Icon(Icons.delete_outline, size: 20, color: Colors.red),
                                                  SizedBox(width: 8),
                                                  Text(loc?.deleteStaff ?? 'Delete Staff', style: const TextStyle(color: Colors.red)),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
