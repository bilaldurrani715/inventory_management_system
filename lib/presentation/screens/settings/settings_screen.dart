import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/presentation/screens/settings/profile_screen.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:provider/provider.dart';
import 'package:inventory_management_system/providers/locale_provider.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

/* ========================= SETTINGS SCREEN ========================= */

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  final TextEditingController _businessNameCtrl = TextEditingController();
  bool loading = true;
  bool syncing = false;
  double syncProgress = 0;
  String syncStatus = '';
  int syncCount = 0;
  String? lastSync;
  bool simpleSalesMode = false;

  bool _showProductUnit = InvoiceTemplateConfig.showProductUnit;
  bool _showProductDiscount = InvoiceTemplateConfig.showProductDiscount;
  bool _showPreviousBalanceInInvoice = InvoiceTemplateConfig.showPreviousBalanceInInvoice;
  bool _showSalesmanInInvoice = InvoiceTemplateConfig.showSalesmanInInvoice;
  bool _requirePasswordForProfit = InvoiceTemplateConfig.requirePasswordForProfit;
  bool _showInvestors = InvoiceTemplateConfig.showInvestors;
  bool _showQarza = InvoiceTemplateConfig.showQarza;
  bool _showDirectSales = InvoiceTemplateConfig.showDirectSales;
  bool _showReserveStock = InvoiceTemplateConfig.showReserveStock;
  bool _enableRoleBasedAccess = InvoiceTemplateConfig.enableRoleBasedAccess;
  bool _enableStockAdjustment = InvoiceTemplateConfig.enableStockAdjustment;

  String _userRole = 'SUPER_ADMIN';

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

  int? _businessId;

  Future<void> _loadBusiness() async {
    _userRole = await UserDao.getUserRole();
    _businessId = await UserDao.getActiveBusinessId();
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'businesses',
      where: 'id = ?',
      whereArgs: [_businessId],
    );

    if (res.isNotEmpty) {
      _businessNameCtrl.text = res.first['name'] as String;
      lastSync = res.first['last_sync_time'] as String?;
    }

    if (_businessId != null) {
      await InvoiceTemplateConfig.initialize(_businessId!);
      _showProductUnit = InvoiceTemplateConfig.showProductUnit;
      _showProductDiscount = InvoiceTemplateConfig.showProductDiscount;
      _showPreviousBalanceInInvoice = InvoiceTemplateConfig.showPreviousBalanceInInvoice;
      _showSalesmanInInvoice = InvoiceTemplateConfig.showSalesmanInInvoice;
      _requirePasswordForProfit = InvoiceTemplateConfig.requirePasswordForProfit;
      _showInvestors = InvoiceTemplateConfig.showInvestors;
      _showQarza = InvoiceTemplateConfig.showQarza;
      _showDirectSales = InvoiceTemplateConfig.showDirectSales;
      _showReserveStock = InvoiceTemplateConfig.showReserveStock;
      _enableRoleBasedAccess = InvoiceTemplateConfig.enableRoleBasedAccess;
      _enableStockAdjustment = InvoiceTemplateConfig.enableStockAdjustment;

      final features = await BusinessSettingsDao.getFeatures(_businessId!);
      final salesModeFeature = features.firstWhere(
        (f) => f['feature_name'] == 'simple_sales_mode',
        orElse: () => {'enabled': 0},
      );
      simpleSalesMode = salesModeFeature['enabled'] == 1;
    }

    setState(() => loading = false);
  }

  Future<void> _toggleSimpleSalesMode(bool val) async {
    if (_businessId == null) return;
    await BusinessSettingsDao.toggleFeature(_businessId!, 'simple_sales_mode', val);
    setState(() {
      simpleSalesMode = val;
    });
  }

  Future<void> _toggleFeature(String name, bool val) async {
    if (_businessId == null) return;
    await BusinessSettingsDao.toggleFeature(_businessId!, name, val);
    setState(() {
      if (name == 'show_product_unit') {
        InvoiceTemplateConfig.showProductUnit = val;
        _showProductUnit = val;
      } else if (name == 'show_previous_balance_in_invoice') {
        InvoiceTemplateConfig.showPreviousBalanceInInvoice = val;
        _showPreviousBalanceInInvoice = val;
      } else if (name == 'show_salesman_in_invoice') {
        InvoiceTemplateConfig.showSalesmanInInvoice = val;
        _showSalesmanInInvoice = val;
      } else if (name == 'show_product_discount') {
        InvoiceTemplateConfig.showProductDiscount = val;
        _showProductDiscount = val;
      } else if (name == 'require_password_for_profit') {
        InvoiceTemplateConfig.requirePasswordForProfit = val;
        _requirePasswordForProfit = val;
      } else if (name == 'show_investors') {
        InvoiceTemplateConfig.showInvestors = val;
        _showInvestors = val;
      } else if (name == 'show_qarza') {
        InvoiceTemplateConfig.showQarza = val;
        _showQarza = val;
      } else if (name == 'show_direct_sales') {
        InvoiceTemplateConfig.showDirectSales = val;
        _showDirectSales = val;
      } else if (name == 'show_reserve_stock') {
        InvoiceTemplateConfig.showReserveStock = val;
        _showReserveStock = val;
      } else if (name == 'enable_role_based_access') {
        InvoiceTemplateConfig.enableRoleBasedAccess = val;
        _enableRoleBasedAccess = val;
      } else if (name == 'enable_stock_adjustment') {
        InvoiceTemplateConfig.enableStockAdjustment = val;
        _enableStockAdjustment = val;
      }
    });
  }

  Future<void> _saveBusiness() async {
    final name = _businessNameCtrl.text.trim();
    if (name.isEmpty) {
      _msg(loc?.businessNameCannotBeEmpty ?? 'Business name cannot be empty');
      return;
    }

    if (_businessId != null) {
      await DatabaseHelper.instance.updateSync(
        'businesses',
        {'name': name},
        where: 'id = ?',
        whereArgs: [_businessId],
      );
      _msg(loc?.businessInformationSaved ?? 'Business information saved');
    }
  }

  void _msg(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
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
        title: Text(AppLocalizations.of(context)?.changePassword ?? 'Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _passwordField(loc?.currentPassword ?? 'Current Password', oldCtrl),
            const SizedBox(height: 12),
            _passwordField(loc?.newPassword ?? 'New Password', newCtrl),
            const SizedBox(height: 12),
            _passwordField(loc?.confirmNewPassword ?? 'Confirm New Password', confirmCtrl),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            child: Text(AppLocalizations.of(context)?.updatePassword ?? 'Update Password'),
            onPressed: () async {
              final currentPass = await _getCurrentPassword();

              if (oldCtrl.text != currentPass) {
                _msg(loc?.incorrectCurrentPassword ?? 'Incorrect current password');
                return;
              }

              if (newCtrl.text.isEmpty) {
                _msg(loc?.passwordCannotBeEmpty ?? 'Password cannot be empty');
                return;
              }

              if (newCtrl.text != confirmCtrl.text) {
                _msg(loc?.passwordsDoNotMatch ?? 'Passwords do not match');
                return;
              }

              await _updatePassword(newCtrl.text);
              if (!mounted) return;
              Navigator.pop(context);
              _msg(loc?.passwordUpdatedSuccessfully ?? 'Password updated successfully');
            },
          ),
        ],
      ),
    );
  }

  Future<void> _changeSecretCodeDialog() async {
    final activeUser = await UserDao.getActiveUserRow();
    final currentSecret = (activeUser?['secret_password'] as String?)?.trim() ?? '';
    final hasExistingCode = currentSecret.isNotEmpty;

    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(hasExistingCode ? (loc?.changePersonalSecretCode ?? 'Change Personal Secret Code') : (loc?.setPersonalSecretCode ?? 'Set Personal Secret Code')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc?.personalSecretCodeUsageNotice ?? 'This personal secret code is used to authorize sensitive actions such as editing/deleting transactions, viewing profit, and product buy prices.',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 16),
              if (hasExistingCode) ...[
                _passwordField(loc?.currentSecretCode ?? 'Current Secret Code', currentCtrl),
                const SizedBox(height: 12),
              ],
              _passwordField(loc?.newSecretCode ?? 'New Secret Code', newCtrl),
              const SizedBox(height: 12),
              _passwordField(loc?.confirmNewSecretCode ?? 'Confirm New Secret Code', confirmCtrl),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1152D4),
              foregroundColor: Colors.white,
            ),
            child: Text(loc?.saveSecretCode ?? 'Save Secret Code'),
            onPressed: () async {
              if (hasExistingCode && currentCtrl.text.trim() != currentSecret) {
                _msg(loc?.incorrectCurrentSecretCode ?? 'Incorrect current secret code');
                return;
              }

              if (newCtrl.text.trim().isEmpty) {
                _msg(loc?.secretCodeCannotBeEmpty ?? 'Secret code cannot be empty');
                return;
              }

              if (newCtrl.text.trim() != confirmCtrl.text.trim()) {
                _msg(loc?.newSecretCodesDoNotMatch ?? 'New secret codes do not match');
                return;
              }

              await UserDao.saveActiveUserSecretPassword(newCtrl.text.trim());
              CloudSyncService().pushChanges();
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              _msg(loc?.secretCodeUpdatedSuccessfully ?? 'Personal secret code updated successfully!');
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
                  title: Text(
                    AppLocalizations.of(context)?.settings ?? 'Settings',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: const Color(0xFFF6F6F8),
                  foregroundColor: const Color(0xFF1152D4),
                ),
          drawer: showSidebar
              ? null
              : const Sidebar(activeRoute: AppRoutes.settings),
          bottomNavigationBar: showSidebar
              ? null
              : BottomNavigationBar(
                  currentIndex: 4,
                  type: BottomNavigationBarType.fixed,
                  selectedItemColor: const Color(0xFF1152D4),
                  unselectedItemColor: Colors.grey,
                  onTap: (idx) {
                    if (idx == 0) Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
                    if (idx == 1) Navigator.pushReplacementNamed(context, AppRoutes.products);
                    if (idx == 2) Navigator.pushReplacementNamed(context, AppRoutes.expenses);
                    if (idx == 3) Navigator.pushReplacementNamed(context, AppRoutes.transaction);
                    if (idx == 4) Navigator.pushReplacementNamed(context, AppRoutes.settings);
                  },
                  items: [
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.dashboard),
                      label: AppLocalizations.of(context)?.home ?? 'Home',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.inventory_2),
                      label: AppLocalizations.of(context)?.items ?? 'Items',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.account_balance_wallet),
                      label: AppLocalizations.of(context)?.expenses ?? 'Expenses',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.add_box),
                      label: AppLocalizations.of(context)?.newTxt ?? 'New',
                    ),
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.settings),
                      label: AppLocalizations.of(context)?.settings ?? 'Settings',
                    ),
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
                                _Header(isMobile: !showSidebar, userRole: _userRole),
                                const SizedBox(height: 24),
                                if (_userRole != 'SALESMAN') ...[
                                  _profileSection(),
                                  const SizedBox(height: 24),
                                  _businessSection(),
                                  const SizedBox(height: 24),
                                  _staffManagementSection(),
                                  const SizedBox(height: 24),
                                  _salesPreferencesSection(),
                                  const SizedBox(height: 24),
                                ],
                                _languageSection(),
                                const SizedBox(height: 24),
                                _securitySection(),
                                const SizedBox(height: 24),
                                if (_userRole != 'SALESMAN') ...[
                                  _recycleBinSection(),
                                  const SizedBox(height: 24),
                                ],
                                _dataSection(),
                                const SizedBox(height: 24),
                                _logoutSection(),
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

  Widget _profileSection() => _Section(
    icon: Icons.person,
    title: loc?.myProfileBusinesses ?? 'My Profile & Businesses',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          loc?.viewYourAccountDetailsSwitchDesc ?? 'View your account details, switch between businesses, or manage multi-branch settings.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.account_circle),
          label: Text(loc?.viewProfileAndBusinesses ?? 'View Profile & Businesses'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          },
        ),
      ],
    ),
  );

  Widget _languageSection() => _Section(
    icon: Icons.language,
    title: AppLocalizations.of(context)?.language ?? 'Language',
    child: Consumer<LocaleProvider>(
      builder: (context, localeProvider, child) {
        return Row(
          children: [
            Text(
              AppLocalizations.of(context)?.selectAppLanguage ?? 'Select app language:',
              style: const TextStyle(color: Colors.black54),
            ),
            const Spacer(),
            DropdownButton<String>(
              value: localeProvider.locale.languageCode,
              items: [
                DropdownMenuItem(value: 'en', child: Text(AppLocalizations.of(context)?.english ?? 'English')),
                DropdownMenuItem(value: 'ur', child: Text(loc?.urdu ?? 'اردو')),
              ],
              onChanged: (String? val) {
                if (val != null) {
                  localeProvider.setLocale(Locale(val));
                }
              },
            ),
          ],
        );
      },
    ),
  );

  Widget _businessSection() => _Section(
    icon: Icons.business,
    title: loc?.businessInformation ?? 'Business Information',
    child: Column(
      children: [
        TextField(
          controller: _businessNameCtrl,
          decoration: InputDecoration(
            labelText: loc?.businessName ?? 'Business Name',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ElevatedButton(
              onPressed: _saveBusiness,
              child: Text(loc?.saveChanges ?? 'Save Changes'),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.tune),
              label: Text(loc?.moreBusinessSettings ?? 'More Business Settings (Invoice, Prefix, Logo...)'),
              onPressed: () async {
                await Navigator.pushNamed(
                  context,
                  AppRoutes.businessSettings,
                  arguments: {'businessId': _businessId ?? 1},
                );
                if (mounted) _loadBusiness();
              },
            ),
          ],
        ),
      ],
    ),
  );

  Widget _staffManagementSection() => _Section(
    icon: Icons.people_alt,
    title: loc?.staffManagement ?? 'Staff Management',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          loc?.manageCashiersSalesmenDesc ?? 'Manage cashiers, salesmen, branch admins, and super admins with granular roles and device synchronization.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.manage_accounts),
          label: Text(loc?.manageStaffAndRoles ?? 'Manage Staff & Roles'),
          onPressed: () {
            Navigator.pushNamed(context, AppRoutes.staff);
          },
        ),
      ],
    ),
  );

  Widget _salesPreferencesSection() => _Section(
    icon: Icons.receipt_long,
    title: loc?.salesInvoicePreferences ?? 'Sales & Invoice Preferences',
    child: Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            loc?.simpleSalesModeTitle ?? 'Simple Sales Mode (Skip Customer Selection)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            loc?.simpleSalesModeDesc ?? 'When enabled, direct sales will automatically select Walk-in Customer and go straight to checkout.',
          ),
          value: simpleSalesMode,
          onChanged: _toggleSimpleSalesMode,
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showProductUnitInInvoice ?? 'Show Product Unit in Invoice / Receipt?'),
          subtitle: Text(loc?.showHideUnitOnInvoiceDesc ?? 'Show or hide unit (e.g. Kg, Box, Pcs) on printed invoice items.'),
          value: _showProductUnit,
          onChanged: (val) => _toggleFeature('show_product_unit', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showProductDiscountInApp ?? 'Show Product Discount (% / Rs) in App?'),
          subtitle: Text(loc?.allowProductLevelDiscountsDesc ?? 'Allow entering product-level discounts (percentage or fixed amount) during sales.'),
          value: _showProductDiscount,
          onChanged: (val) => _toggleFeature('show_product_discount', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showPreviousNetBalanceInvoice ?? 'Show Previous & Net Balance in Printed Invoices?'),
          subtitle: Text(loc?.hideToShowCurrentInvoiceOnlyDesc ?? 'Hide to show only Current Invoice Total, Received, & Balance.'),
          value: _showPreviousBalanceInInvoice,
          onChanged: (val) => _toggleFeature('show_previous_balance_in_invoice', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showSalesmanInInvoice ?? 'Show Salesman in Printed Invoices?'),
          subtitle: Text(loc?.showHideSalesmanOnInvoiceDesc ?? 'Show or hide Salesman section/name from printed invoices.'),
          value: _showSalesmanInInvoice,
          onChanged: (val) => _toggleFeature('show_salesman_in_invoice', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.requireSecretPasswordProfit ?? 'Require Secret Password for Dashboard Profit?'),
          subtitle: Text(loc?.requireSecretPassProfitDesc ?? 'Require a secret password to view/reveal Profit on the Dashboard (shows **** by default).'),
          value: _requirePasswordForProfit,
          onChanged: (val) => _toggleFeature('require_password_for_profit', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showInvestorsModule ?? 'Show Investors Module in App?'),
          subtitle: Text(loc?.enableDisableInvestorsDesc ?? 'Enable or disable Investors screen and investment tracking.'),
          value: _showInvestors,
          onChanged: (val) => _toggleFeature('show_investors', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showQarzaModule ?? 'Show Qarza / Loan Management Module?'),
          subtitle: Text(loc?.enableDisableQarzaDesc ?? 'Enable or disable Qarza (Loans Given / Taken) screen and tracking.'),
          value: _showQarza,
          onChanged: (val) => _toggleFeature('show_qarza', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.showDirectSalesModule ?? 'Show Direct Sales Module in App?'),
          subtitle: Text(loc?.enableDisableDirectSalesDesc ?? 'Enable or disable Direct Sales screen and direct sales tracking.'),
          value: _showDirectSales,
          onChanged: (val) => _toggleFeature('show_direct_sales', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show Reserve Stock Module?'),
          subtitle: const Text('Enable or disable Reserved Sales screen and reserve stock option in sales.'),
          value: _showReserveStock,
          onChanged: (val) => _toggleFeature('show_reserve_stock', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.enableRoleBasedAccess ?? 'Enable Role-Based Access & Staff Management?'),
          subtitle: Text(loc?.enableRoleRestrictionsDesc ?? 'Enable role restrictions (e.g., restrict salesman from deleting entries) and show Staff Management.'),
          value: _enableRoleBasedAccess,
          onChanged: (val) => _toggleFeature('enable_role_based_access', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(loc?.enableStockAdjustment ?? 'Enable Stock Zero-Out & Adjustment?'),
          subtitle: Text(loc?.allowZeroOutStockDesc ?? 'Allow zeroing out or adjusting product stock with audit trail (Secret Password Protected).'),
          value: _enableStockAdjustment,
          onChanged: (val) => _toggleFeature('enable_stock_adjustment', val),
          activeThumbColor: const Color(0xFF1152D4),
        ),
      ],
    ),
  );

  Widget _securitySection() => _Section(
    icon: Icons.lock,
    title: AppLocalizations.of(context)?.security ?? 'Security',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)?.protectAccessUsingASecurePassword ?? 'Protect access using a secure password.',
          style: const TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.password),
              label: Text(AppLocalizations.of(context)?.changePassword ?? 'Change App Lock PIN'),
              onPressed: _changePasswordDialog,
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.key),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1152D4),
                foregroundColor: Colors.white,
              ),
              label: Text(loc?.setChangePersonalSecretCode ?? 'Set / Change Personal Secret Code'),
              onPressed: _changeSecretCodeDialog,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _recycleBinSection() => _Section(
    icon: Icons.delete_sweep_outlined,
    title: 'Data Recovery',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'View and restore deleted bills and payments.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.restore_from_trash),
          label: const Text('Recycle Bin'),
          onPressed: () {
            Navigator.pushNamed(context, AppRoutes.deletedItems);
          },
        ),
      ],
    ),
  );

  Widget _dataSection() => _Section(
    icon: Icons.sync,
    title: AppLocalizations.of(context)?.cloudBackupSyncSupabase ?? 'Cloud Backup & Sync (Supabase)',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)?.synchronizeYourLocalDataWithTheCloudThisAllowsYouToBackupYourInventoryAndSyncAcrossMultipleDevices ?? 'Synchronize your local data with the cloud. This allows you to backup your inventory and sync across multiple devices.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 8),
        if (lastSync != null)
          Text(
            '${loc?.lastSyncColon ?? "Last sync:"} ${lastSync!.split('T').join(' ').split('.').first}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.blueGrey,
            ),
          ),
        const SizedBox(height: 16),
        if (syncing) ...[
          LinearProgressIndicator(
            value: syncProgress,
            borderRadius: BorderRadius.circular(10),
            minHeight: 8,
          ),
          const SizedBox(height: 8),
          Text(
            '$syncStatus (${(syncProgress * 100).toInt()}%) - $syncCount ${loc?.recordsSynced ?? "records synced"}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.blueAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync),
              label: Text(syncing ? (loc?.syncing ?? 'Syncing...') : (loc?.backupAndSyncNow ?? 'Backup & Sync Now')),
              onPressed: syncing ? null : _syncNow,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh, color: Colors.redAccent),
              label: Text(
                AppLocalizations.of(context)?.forceReSyncAll ?? 'Force Re-sync All',
                style: TextStyle(color: Colors.redAccent),
              ),
              onPressed: syncing ? null : _forceResync,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_download),
              label: Text(
                syncing ? (loc?.downloading ?? 'Downloading...') : (loc?.downloadDataFromCloud ?? 'Download Data from Cloud'),
              ),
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
        title: Text(AppLocalizations.of(context)?.forceReSync ?? 'Force Re-sync?'),
        content: Text(
          loc?.forceResyncNotice ?? 'This will mark all local records as "unsynced" and attempt to upload everything to the cloud again. Use this if you cleared your cloud database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context)?.proceed ?? 'Proceed', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.resetSyncStatus();
      _msg(
        loc?.allRecordsMarkedAsUnsynced ?? 'All records marked as unsynced. Click "Backup & Sync Now" to upload.',
      );
    }
  }

  Future<void> _syncNow() async {
    final syncService = CloudSyncService();
    if (syncService.state.value == SyncState.syncing) return;

    setState(() {
      syncing = true;
      syncProgress = 0;
      syncStatus = loc?.starting ?? 'Starting...';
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
        _msg(loc?.synchronizationCompletedSuccessfully ?? 'Synchronization completed successfully');
      }
    } catch (e) {
      AppLogger.e('Sync error: $e', e);
      if (mounted) {
        _msg(
          loc?.syncFailedNotice ?? 'Sync failed: Check your internet connection or cloud credentials',
        );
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
      syncStatus = loc?.downloading ?? 'Downloading...';
      syncCount = 0;
    });

    try {
      await syncService.pullChanges(
        forceFullDownload: true,
        onProgress: (table, idx, total, count) {
          if (mounted) {
            String label;
            if (table == 'parties_balance') {
              label = loc?.calculatingPartyBalances ?? 'Calculating party balances...';
            } else if (table == 'reconcile_stock') {
              label = loc?.reconcilingStock ?? 'Reconciling stock...';
            } else if (table == 'complete') {
              label = loc?.downloadComplete ?? 'Download complete!';
            } else {
              final formatted = table
                  .split('_')
                  .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
                  .join(' ');
              label = 'Downloading $formatted...';
            }
            setState(() {
              syncStatus = label;
              syncProgress = (idx / total).clamp(0.0, 1.0);
              syncCount = count;
            });
          }
        },
      );
      if (mounted) {
        await _loadBusiness(); // Refresh last sync time
        _msg(loc?.dataDownloadedSuccessfully ?? 'Data downloaded successfully');
      }
    } catch (e) {
      AppLogger.e('Sync error: $e', e);
      if (mounted) {
        _msg(
          loc?.downloadFailedNotice ?? 'Download failed: Check your internet connection or cloud credentials',
        );
      }
    } finally {
      if (mounted) setState(() => syncing = false);
    }
  }

  Widget _logoutSection() => _Section(
    icon: Icons.logout,
    title: AppLocalizations.of(context)?.account ?? 'Account',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context)?.logOutOfYourAccountThisWillRemoveYourLocalPinAndRequireYouToLoginWithYourEmailAndPasswordNextTime ?? 'Log out of your account. This will remove your local PIN and require you to login with your Email and Password next time.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          icon: const Icon(Icons.logout),
          label: Text(AppLocalizations.of(context)?.logOut ?? 'Log Out'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(AppLocalizations.of(context)?.logOutAlt ?? 'Log Out?'),
                content: Text(
                  AppLocalizations.of(context)?.areYouSureYouWantToLogOutYourUnsyncedLocalDataWillBeLost ?? 'Are you sure you want to log out? Your unsynced local data will be lost.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(
                      AppLocalizations.of(context)?.logOut ?? 'Log Out',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            );
            if (confirm == true) {
              await UserDao.logout();
              if (mounted) {
                Navigator.pushReplacementNamed(context, AppRoutes.login);
              }
            }
          },
        ),
      ],
    ),
  );
}

/* ========================= SHARED UI ========================= */

class _Header extends StatelessWidget {
  final bool isMobile;
  final String userRole;
  const _Header({required this.isMobile, this.userRole = 'SUPER_ADMIN'});

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context)?.settings ?? 'Settings',
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: userRole == 'SUPER_ADMIN'
                    ? const Color(0xFF4F46E5).withValues(alpha: 0.1)
                    : userRole == 'BRANCH_ADMIN'
                        ? const Color(0xFF0284C7).withValues(alpha: 0.1)
                        : const Color(0xFF059669).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: userRole == 'SUPER_ADMIN'
                      ? const Color(0xFF4F46E5).withValues(alpha: 0.4)
                      : userRole == 'BRANCH_ADMIN'
                          ? const Color(0xFF0284C7).withValues(alpha: 0.4)
                          : const Color(0xFF059669).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    userRole == 'SUPER_ADMIN'
                        ? Icons.admin_panel_settings
                        : userRole == 'BRANCH_ADMIN'
                            ? Icons.business_center
                            : Icons.badge,
                    size: 14,
                    color: userRole == 'SUPER_ADMIN'
                        ? const Color(0xFF4F46E5)
                        : userRole == 'BRANCH_ADMIN'
                            ? const Color(0xFF0284C7)
                            : const Color(0xFF059669),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    userRole == 'SUPER_ADMIN'
                        ? (AppLocalizations.of(context)?.superAdmin ?? 'SUPER ADMIN')
                        : userRole == 'BRANCH_ADMIN'
                            ? (AppLocalizations.of(context)?.branchAdmin ?? 'BRANCH ADMIN')
                            : (AppLocalizations.of(context)?.salesman ?? 'SALESMAN'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: userRole == 'SUPER_ADMIN'
                          ? const Color(0xFF4F46E5)
                          : userRole == 'BRANCH_ADMIN'
                              ? const Color(0xFF0284C7)
                              : const Color(0xFF059669),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          AppLocalizations.of(context)?.businessSecurityDataManagement ?? 'Business, security & data management',
          style: const TextStyle(color: Colors.black54),
        ),
      ],
    );

    final logo = InkWell(
      onTap: () async {
        final url = Uri.parse('https://www.jabirulabs.com');
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        }
      },
      child: Column(
        children: [
          Image.asset('assets/logo/Web-Black-Logo.png', scale: 20),
          Text(
            AppLocalizations.of(context)?.developedByJabiruLabs ?? 'Developed by Jabiru Labs',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1152D4),
            ),
          ),
        ],
      ),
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

    return Row(children: [title, const Spacer(), logo]);
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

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
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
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


class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Divider(),
        SizedBox(height: 12),
        Text(
          AppLocalizations.of(context)?.offlineInventorySystem ?? 'Offline Inventory System',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        SizedBox(height: 4),
        InkWell(
          onTap: () async {
            final url = Uri.parse('https://www.jabirulabs.com');
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
            }
          },
          child: Text(
            AppLocalizations.of(context)?.developedByJabiruLabs ?? 'Developed by Jabiru Labs',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1152D4),
            ),
          ),
        ),
      ],
    );
  }
}
