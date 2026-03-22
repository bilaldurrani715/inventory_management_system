import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';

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

  @override
  void initState() {
    super.initState();
    _menuScrollCtrl = ScrollController();
  }

  @override
  void dispose() {
    _menuScrollCtrl.dispose();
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
        color: isActive ? const Color(0xFF1152D4).withOpacity(0.1) : null,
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
