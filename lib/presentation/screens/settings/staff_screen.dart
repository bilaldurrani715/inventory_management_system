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
      _staff = await db.query('users', where: 'is_deleted = 0');
    } else {
      // Branch Admin only sees staff assigned to their business branch
      _staff = await db.query(
        'users',
        where: 'assigned_business_id = ? AND is_deleted = 0',
        whereArgs: [_activeBusinessId],
      );
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _showAddStaffDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    String selectedRole = 'SALESMAN';
    int? selectedBusinessId = _userRole == 'SUPER_ADMIN' ? null : _activeBusinessId;

    try {
      await showDialog(
        context: context,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(
                  AppLocalizations.of(context)?.addStaffMember ?? 'Add Staff Member',
                  style: TextStyle(fontWeight: FontWeight.bold),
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
                        const SizedBox(height: 16),

                        // Role selection dropdown
                        DropdownButtonFormField<String>(
                          initialValue: selectedRole,
                          decoration: InputDecoration(
                            labelText: 'Role',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            DropdownMenuItem(value: 'BRANCH_ADMIN', child: Text(AppLocalizations.of(context)?.branchAdmin ?? 'Branch Admin')),
                            DropdownMenuItem(value: 'SALESMAN', child: Text(AppLocalizations.of(context)?.salesman ?? 'Salesman')),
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
                            decoration: const InputDecoration(
                              labelText: 'Assign Branch/Business',
                              border: OutlineInputBorder(),
                            ),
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
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1152D4),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;

                      final now = DateTime.now().toIso8601String();

                      // If role is SUPER_ADMIN, business ID must be null
                      final assignedId = selectedRole == 'SUPER_ADMIN' ? null : selectedBusinessId;

                      await DatabaseHelper.instance.insertSync('users', {
                        'name': nameCtrl.text.trim(),
                        'email': emailCtrl.text.trim(),
                        'phone': phoneCtrl.text.trim(),
                        'role': selectedRole,
                        'assigned_business_id': assignedId,
                        'uuid': const Uuid().v4(),
                        'created_at': now,
                      });

                      if (!context.mounted) return;
                      Navigator.pop(context);
                      _loadData();
                    },
                    child: Text(AppLocalizations.of(context)?.add ?? 'Add'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      // Dispose controllers AFTER the dialog is fully closed and the widget
      // tree has settled, to avoid 'controller used after dispose' errors.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameCtrl.dispose();
        emailCtrl.dispose();
        phoneCtrl.dispose();
      });
    }
  }


  Future<void> _deleteStaff(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)?.removeStaffMember ?? 'Remove Staff Member'),
        content: Text(AppLocalizations.of(context)?.areYouSureYouWantToRemoveThisStaffMember ?? 'Are you sure you want to remove this staff member?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.of(context)?.remove ?? 'Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteSync('users', where: 'id = ?', whereArgs: [id]);
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showSidebar = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      appBar: showSidebar
          ? null
          : AppBar(
              title: Text(
                AppLocalizations.of(context)?.staffManagement ?? 'Staff Management',
                style: TextStyle(fontWeight: FontWeight.bold),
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
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _userRole == 'SUPER_ADMIN'
                                  ? 'Manage all user profiles and staff roles across branches.'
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
                                child: Text(AppLocalizations.of(context)?.noStaffMembersRegisteredYet ?? 'No staff members registered yet.', style: TextStyle(fontSize: 16)),
                              )
                            : ListView.builder(
                                itemCount: _staff.length,
                                itemBuilder: (context, index) {
                                  final member = _staff[index];
                                  final branchId = member['assigned_business_id'] as int?;
                                  final branchName = branchId == null
                                      ? 'All Branches (Super)'
                                      : _businesses.firstWhere(
                                          (b) => b['id'] == branchId,
                                          orElse: () => {'name': 'Unknown Branch'},
                                        )['name'];

                                  return AppCard(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: member['role'] == 'SUPER_ADMIN'
                                            ? Colors.purple.shade50
                                            : member['role'] == 'BRANCH_ADMIN'
                                                ? Colors.blue.shade50
                                                : Colors.green.shade50,
                                        child: Icon(
                                          member['role'] == 'SUPER_ADMIN'
                                              ? Icons.admin_panel_settings
                                              : member['role'] == 'BRANCH_ADMIN'
                                                  ? Icons.storefront
                                                  : Icons.point_of_sale,
                                          color: member['role'] == 'SUPER_ADMIN'
                                              ? Colors.purple
                                              : member['role'] == 'BRANCH_ADMIN'
                                                  ? Colors.blue
                                                  : Colors.green,
                                        ),
                                      ),
                                      title: Text(
                                        member['name'] ?? 'No Name',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text('Email: ${member['email'] ?? '-'}  •  Phone: ${member['phone'] ?? '-'}'),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Role: ${member['role']}  •  Branch: $branchName',
                                            style: const TextStyle(fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                      trailing: member['role'] == 'SUPER_ADMIN'
                                          ? null // Do not delete super admin
                                          : IconButton(
                                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                                              onPressed: () => _deleteStaff(member['id'] as int),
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
