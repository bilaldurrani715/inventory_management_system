import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/dashboard_dao.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  String? _email;
  String? _name;
  String? _phone;
  List<Map<String, dynamic>> _businesses = [];
  final Map<int, Map<String, dynamic>> _businessSummaries = {};
  int _activeBusinessId = 1;

  final Map<String, dynamic> _overallSummary = {
    'products': 0,
    'customers': 0,
    'suppliers': 0,
    'inventory_value': 0.0,
    'sales': 0.0,
    'purchases': 0.0,
    'receivable': 0.0,
    'payable': 0.0,
    'expenses': 0.0,
    'cash_balance': 0.0,
  };

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      _email = user?.email;

      final activeUser = await UserDao.getActiveUserRow();
      if (activeUser != null) {
        _name = activeUser['name'] as String?;
        _phone = activeUser['phone'] as String?;
      }

      final isSuper = await UserDao.isSuperAdmin();
      _activeBusinessId = await UserDao.getActiveBusinessId();

      final businesses = await UserDao.getAllBusinesses();
      if (isSuper) {
        _businesses = List<Map<String, dynamic>>.from(businesses);
      } else {
        final assignedId = await UserDao.getAssignedBusinessId() ?? _activeBusinessId;
        _businesses = List<Map<String, dynamic>>.from(businesses.where((b) => b['id'] == assignedId));
        _activeBusinessId = assignedId;
      }

      for (var key in _overallSummary.keys) {
        _overallSummary[key] = key.contains('value') || key.contains('sales') || key.contains('purchases') || key.contains('receivable') || key.contains('payable') || key.contains('expenses') || key.contains('balance') ? 0.0 : 0;
      }

      for (var b in _businesses) {
        final bId = b['id'] as int;
        final stats = await DashboardDao.getBusinessStats(bId);
        _businessSummaries[bId] = stats;

        _overallSummary['products'] = (_overallSummary['products'] as int) + (stats['products'] as int);
        _overallSummary['customers'] = (_overallSummary['customers'] as int) + (stats['customers'] as int);
        _overallSummary['suppliers'] = (_overallSummary['suppliers'] as int) + (stats['suppliers'] as int);
        
        _overallSummary['inventory_value'] = (_overallSummary['inventory_value'] as double) + (stats['inventory_value'] as double);
        _overallSummary['sales'] = (_overallSummary['sales'] as double) + (stats['sales'] as double);
        _overallSummary['purchases'] = (_overallSummary['purchases'] as double) + (stats['purchases'] as double);
        _overallSummary['receivable'] = (_overallSummary['receivable'] as double) + (stats['receivable'] as double);
        _overallSummary['payable'] = (_overallSummary['payable'] as double) + (stats['payable'] as double);
        _overallSummary['expenses'] = (_overallSummary['expenses'] as double) + (stats['expenses'] as double);
        _overallSummary['cash_balance'] = (_overallSummary['cash_balance'] as double) + (stats['cash_balance'] as double);
      }
    } catch (e) {
      AppLogger.e("Error loading profile: $e", e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F6F8),
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)?.myProfileBusinesses ?? 'My Profile & Businesses',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFF6F6F8),
        foregroundColor: AppColors.primary,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildUserInfoCard(),
                      const SizedBox(height: 24),
                      _buildOverallSummaryCard(),
                      const SizedBox(height: 32),
                      Text(
                        'My Businesses (${_businesses.length})',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_businesses.isEmpty)
                        Text(AppLocalizations.of(context)?.noBusinessesFound ?? 'No businesses found.')
                      else
                        ..._businesses.map((b) => _buildBusinessCard(b)),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildOverallSummaryCard() {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)?.overallAccountSummary ?? 'Overall Account Summary',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context)?.aggregateMetricsAcrossAllYourOwnedBusinesses ?? 'Aggregate metrics across all your owned businesses.',
            style: TextStyle(color: AppColors.textLight, fontSize: 14),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(),
          ),
          Wrap(
            spacing: 16,
            runSpacing: 24,
            children: [
              _buildStatItem('Total Businesses', _businesses.length.toString(), Icons.domain, Colors.indigo, width: 120),
              _buildStatItem('Products', _overallSummary['products'].toString(), Icons.inventory_2, Colors.blue, width: 120),
              _buildStatItem('Customers', _overallSummary['customers'].toString(), Icons.people, Colors.teal, width: 120),
              _buildStatItem('Suppliers', _overallSummary['suppliers'].toString(), Icons.local_shipping, Colors.orange, width: 120),
              _buildStatItem('Inventory Value', _overallSummary['inventory_value'].toStringAsFixed(2), Icons.category, Colors.purple, width: 120),
              _buildStatItem('Total Sales', _overallSummary['sales'].toStringAsFixed(2), Icons.point_of_sale, Colors.green, width: 120),
              _buildStatItem('Total Purchases', _overallSummary['purchases'].toStringAsFixed(2), Icons.shopping_cart, Colors.red, width: 120),
              _buildStatItem('Receivable', _overallSummary['receivable'].toStringAsFixed(2), Icons.arrow_downward, Colors.greenAccent, width: 120),
              _buildStatItem('Payable', _overallSummary['payable'].toStringAsFixed(2), Icons.arrow_upward, Colors.redAccent, width: 120),
              _buildStatItem('Expenses', _overallSummary['expenses'].toStringAsFixed(2), Icons.money_off, Colors.deepOrange, width: 120),
              _buildStatItem('Cash Balance', _overallSummary['cash_balance'].toStringAsFixed(2), Icons.account_balance_wallet, AppColors.primary, width: 120),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfoCard() {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            child: const Icon(Icons.person, size: 40, color: AppColors.primary),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _name?.isNotEmpty == true ? _name! : 'User Profile',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: AppColors.primary),
                      onPressed: _showEditProfileDialog,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_email != null)
                  Row(
                    children: [
                      const Icon(
                        Icons.email,
                        size: 16,
                        color: AppColors.textLight,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _email!,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textLight,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 4),
                if (_phone != null && _phone!.isNotEmpty)
                  Row(
                    children: [
                      const Icon(
                        Icons.phone,
                        size: 16,
                        color: AppColors.textLight,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _phone!,
                        style: const TextStyle(
                          color: AppColors.textLight,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    AppLocalizations.of(context)?.activeAccount ?? 'Active Account',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessCard(Map<String, dynamic> business) {
    final loc = AppLocalizations.of(context);
    final bId = business['id'] as int;
    final name = business['name'] as String? ?? (loc?.unnamedBusiness ?? 'Unnamed Business');
    final createdAt = business['created_at'] as String? ?? '';

    String formattedDate = '';
    if (createdAt.isNotEmpty) {
      try {
        final d = DateTime.parse(createdAt);
        formattedDate = "${d.day}/${d.month}/${d.year}";
      } catch (_) {}
    }

    final isActive = bId == _activeBusinessId;

    final summary = _businessSummaries[bId] ?? {};
    final products = summary['products'] ?? 0;
    final customers = summary['customers'] ?? 0;
    final suppliers = summary['suppliers'] ?? 0;
    final inventoryValue = summary['inventory_value'] ?? 0.0;
    final sales = summary['sales'] ?? 0.0;
    final purchases = summary['purchases'] ?? 0.0;
    final rec = summary['receivable'] ?? 0.0;
    final pay = summary['payable'] ?? 0.0;
    final expenses = summary['expenses'] ?? 0.0;
    final cash = summary['cash_balance'] ?? 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: isActive
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary, width: 2),
            )
          : null,
      child: AppCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.store, color: AppColors.primary),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppLocalizations.of(context)?.current ?? 'CURRENT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ]
                        ],
                      ),
                      if (formattedDate.isNotEmpty)
                        Text(
                          'Created: $formattedDate',
                          style: const TextStyle(
                            color: AppColors.textLight,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (val) {
                    if (val == 'switch') {
                      _switchToBusiness(bId);
                    } else if (val == 'edit') {
                      Navigator.pushNamed(context, AppRoutes.businessSettings, arguments: {'businessId': bId});
                    } else if (val == 'details') {
                      _msg(loc?.viewDetailsComingSoon ?? 'View Details coming soon.');
                    }
                  },
                  itemBuilder: (context) => [
                    if (!isActive)
                      PopupMenuItem(
                        value: 'switch',
                        child: Text(AppLocalizations.of(context)?.switchToBusiness ?? 'Switch to Business'),
                      ),
                    PopupMenuItem(
                      value: 'edit',
                      child: Text(AppLocalizations.of(context)?.editBusiness ?? 'Edit Business'),
                    ),
                    PopupMenuItem(
                      value: 'details',
                      child: Text(AppLocalizations.of(context)?.viewDetails ?? 'View Details'),
                    ),
                  ],
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(),
            ),
            Wrap(
              spacing: 16,
              runSpacing: 24,
              children: [
                _buildStatItem('Products', products.toString(), Icons.inventory_2, Colors.blue, width: 100),
                _buildStatItem('Customers', customers.toString(), Icons.people, Colors.teal, width: 100),
                _buildStatItem('Suppliers', suppliers.toString(), Icons.local_shipping, Colors.orange, width: 100),
                _buildStatItem('Inventory', inventoryValue.toStringAsFixed(2), Icons.category, Colors.purple, width: 100),
                _buildStatItem('Sales', sales.toStringAsFixed(2), Icons.point_of_sale, Colors.green, width: 100),
                _buildStatItem('Purchases', purchases.toStringAsFixed(2), Icons.shopping_cart, Colors.red, width: 100),
                _buildStatItem('Receivable', rec.toStringAsFixed(2), Icons.arrow_downward, Colors.greenAccent, width: 100),
                _buildStatItem('Payable', pay.toStringAsFixed(2), Icons.arrow_upward, Colors.redAccent, width: 100),
                _buildStatItem('Expenses', expenses.toStringAsFixed(2), Icons.money_off, Colors.deepOrange, width: 100),
                _buildStatItem('Cash', cash.toStringAsFixed(2), Icons.account_balance_wallet, AppColors.primary, width: 100),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color, {
    double width = 80,
  }) {
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: AppColors.textLight, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _switchToBusiness(int businessId) async {
    await UserDao.setActiveBusinessId(businessId);
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
  }

  Future<void> _showEditProfileDialog() async {
    final loc = AppLocalizations.of(context);
    final activeUser = await UserDao.getActiveUserRow();
    final nameCtrl = TextEditingController(text: _name);
    final phoneCtrl = TextEditingController(text: _phone);
    final secretCodeCtrl = TextEditingController(
      text: (activeUser?['secret_password'] as String?) ?? '',
    );

    bool obscureSecretCode = true;

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(AppLocalizations.of(context)?.editProfile ?? 'Edit Profile'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.name ?? 'Name',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: phoneCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.phone ?? 'Phone',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: secretCodeCtrl,
                      obscureText: obscureSecretCode,
                      decoration: InputDecoration(
                        labelText: loc?.personalSecretCodeForEditDelete ?? 'Personal Secret Code (for Edit/Delete)',
                        border: const OutlineInputBorder(),
                        helperText: loc?.usedToAuthorizeEditDeleteProfit ?? 'Used to authorize editing/deleting entries & viewing profit',
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureSecretCode ? Icons.visibility_off : Icons.visibility,
                          ),
                          onPressed: () {
                            setDialogState(() {
                              obscureSecretCode = !obscureSecretCode;
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final secretVal = secretCodeCtrl.text.trim().isNotEmpty
                    ? secretCodeCtrl.text.trim()
                    : null;

                if (activeUser != null) {
                  final id = activeUser['id'] as int;
                  await DatabaseHelper.instance.updateSync(
                    'users',
                    {
                      'name': nameCtrl.text,
                      'phone': phoneCtrl.text,
                      'secret_password': secretVal,
                      'updated_at': DateTime.now().toIso8601String(),
                    },
                    where: 'id = ?',
                    whereArgs: [id],
                  );
                } else {
                  await DatabaseHelper.instance.insertSync('users', {
                    'name': nameCtrl.text,
                    'phone': phoneCtrl.text,
                    'secret_password': secretVal,
                    'uuid': Supabase.instance.client.auth.currentUser?.id,
                    'created_at': DateTime.now().toIso8601String(),
                  });
                }

                CloudSyncService().pushChanges();

                if (!context.mounted) return;
                setState(() {
                  _name = nameCtrl.text;
                  _phone = phoneCtrl.text;
                });
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(loc?.profileUpdatedSuccessfully ?? 'Profile updated successfully!')),
                );
              },
              child: Text(AppLocalizations.of(context)?.save ?? 'Save'),
            ),
          ],
        );
      },
    );
  },
);
}
}
