import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/salesman_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

const double kTabletWidth = 900;

class SalesmanListScreen extends StatefulWidget {
  const SalesmanListScreen({super.key});

  @override
  State<SalesmanListScreen> createState() => _SalesmanListScreenState();
}

class _SalesmanListScreenState extends State<SalesmanListScreen> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  bool loading = true;
  List<Map<String, dynamic>> salesmen = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final businessId = await UserDao.getActiveBusinessId();
    salesmen = await SalesmanDao.getSalesmenSummary(businessId);
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final title = loc?.salesmanTracking ?? loc?.salesman ?? 'Salesman Tracking';

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= kTabletWidth;

        return Scaffold(
          appBar: showSidebar
              ? null
              : AppBar(
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  centerTitle: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                ),
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.salesmen),
          body: Row(
            children: [
              if (showSidebar) const Sidebar(activeRoute: AppRoutes.salesmen),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(width < 600 ? 16 : 24),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : _content(isMobile: width < 600, title: title),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _content({required bool isMobile, required String title}) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isMobile) ...[
          Text(
            title,
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: AppCard(
            padding: EdgeInsets.zero,
            child: AppPaginatedTable(
              columns: [
                const DataColumn(
                  label: Text(
                    '#',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                DataColumn(label: Text(loc?.salesmanName ?? 'Salesman Name')),
                DataColumn(label: Text(loc?.totalCustomers ?? 'Total Customers')),
                DataColumn(label: Text(loc?.totalSale ?? 'Total Sale')),
                DataColumn(label: Text(loc?.received ?? 'Received')),
                DataColumn(label: Text(loc?.balance ?? 'Balance')),
                DataColumn(label: Text(loc?.action ?? 'Action')),
              ],
              items: salesmen,
              buildIndexedRow: (index, item) {
                final String name = item['salesman'] ?? '-';
                final int customers = item['total_customers'] as int? ?? 0;
                final double totalSale = (item['total_sale'] as num?)?.toDouble() ?? 0.0;
                final double received = (item['received_amount'] as num?)?.toDouble() ?? 0.0;
                final double balance = totalSale - received;

                return DataRow(
                  cells: [
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ),
                    DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(customers.toString())),
                    DataCell(Text(totalSale.toStringAsFixed(2))),
                    DataCell(Text(received.toStringAsFixed(2), style: const TextStyle(color: Colors.green))),
                    DataCell(Text(balance.toStringAsFixed(2), style: TextStyle(color: balance > 0 ? Colors.red : Colors.green))),
                    DataCell(
                      IconButton(
                        icon: const Icon(Icons.arrow_forward_ios, size: 18),
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.salesmanDetail,
                            arguments: {'salesman': name},
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
