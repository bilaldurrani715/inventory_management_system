import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/salesman_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_paginated_table.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

class SalesmanDetailScreen extends StatefulWidget {
  final String salesman;
  const SalesmanDetailScreen({super.key, required this.salesman});

  @override
  State<SalesmanDetailScreen> createState() => _SalesmanDetailScreenState();
}

class _SalesmanDetailScreenState extends State<SalesmanDetailScreen> with SingleTickerProviderStateMixin {
  AppLocalizations? get loc => AppLocalizations.of(context);
  late final TabController _tabController;
  bool loading = true;

  List<Map<String, dynamic>> productSummary = [];
  List<Map<String, dynamic>> customerSummary = [];

  Set<int> selectedCustomerIds = {};
  bool selectAllCustomers = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final businessId = await UserDao.getActiveBusinessId();
    productSummary = await SalesmanDao.getSalesmanProductSummary(businessId, widget.salesman);
    customerSummary = await SalesmanDao.getSalesmanCustomerSummary(businessId, widget.salesman);
    
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bool showSidebar = width >= 900;
        final title = "${loc?.salesmanColon ?? 'Salesman:'} ${widget.salesman}";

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
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: AppColors.primary),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primary,
          tabs: [
            Tab(text: loc?.productsSold ?? 'Products Sold'),
            Tab(text: loc?.customerDetails ?? 'Customer Details'),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildProductSummary(),
              _buildCustomerSummary(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProductSummary() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: AppPaginatedTable(
        columns: [
          DataColumn(label: Text(loc?.productName ?? 'Product Name')),
          DataColumn(label: Text(loc?.totalUnitsSold ?? 'Total Units Sold')),
          DataColumn(label: Text(loc?.totalSaleAmount ?? 'Total Sale Amount')),
        ],
        items: productSummary,
        buildRow: (item) {
          final String name = item['product_name'] ?? '-';
          final double qty = (item['total_quantity'] as num?)?.toDouble() ?? 0.0;
          final double amount = (item['total_amount'] as num?)?.toDouble() ?? 0.0;

          return DataRow(
            cells: [
              DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
              DataCell(Text(qty.toStringAsFixed(2))),
              DataCell(Text(amount.toStringAsFixed(2))),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCustomerSummary() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Checkbox(
                    value: selectAllCustomers,
                    onChanged: (v) {
                      setState(() {
                        selectAllCustomers = v ?? false;
                        if (selectAllCustomers) {
                          selectedCustomerIds = customerSummary.map((e) => e['customer_id'] as int).toSet();
                        } else {
                          selectedCustomerIds.clear();
                        }
                      });
                    },
                  ),
                  Text(loc?.selectAll ?? 'Select All'),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.print, size: 20),
                    label: Text(loc?.printRecoverySheet ?? 'Print Recovery Sheet'),
                    onPressed: selectedCustomerIds.isEmpty
                        ? null
                        : () async {
                            final recoveryCustomers = customerSummary
                                .where((c) => selectedCustomerIds.contains(c['customer_id']))
                                .map((c) => {
                                      'id': c['customer_id'],
                                      'name': c['customer_name'],
                                      'address': c['customer_address'] ??
                                          c['address'] ??
                                          c['customer_phone'] ??
                                          '-',
                                      'total_amount': (c['total_sale'] as num?)?.toDouble() ?? 0.0,
                                      'settled_amount': (c['received_amount'] as num?)?.toDouble() ?? 0.0,
                                    })
                                .toList();
                            await PdfService.generateCustomerRecoverySheet(
                              context: context,
                              customers: recoveryCustomers,
                            );
                          },
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(loc?.printPdf ?? 'Print PDF'),
                    onPressed: selectedCustomerIds.isEmpty
                        ? null
                        : () async {
                            final selected = customerSummary
                                .where((c) => selectedCustomerIds.contains(c['customer_id']))
                                .toList();
                            await PdfService.generateSalesmanCustomerReportPdf(
                              salesman: widget.salesman,
                              customers: selected,
                              context: context,
                            );
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: AppCard(
            padding: EdgeInsets.zero,
            child: AppPaginatedTable(
              columns: [
                DataColumn(label: Text(loc?.selShort ?? 'Sel')),
                DataColumn(label: Text(loc?.customerName ?? 'Customer Name')),
                DataColumn(label: Text(loc?.phone ?? 'Phone')),
                DataColumn(label: Text(loc?.totalSale ?? 'Total Sale')),
                DataColumn(label: Text(loc?.received ?? 'Received')),
                DataColumn(label: Text(loc?.balance ?? 'Balance')),
              ],
              items: customerSummary,
              buildRow: (item) {
                final int id = item['customer_id'] ?? 0;
                final String name = item['customer_name'] ?? '-';
                final String phone = item['customer_phone'] ?? '-';
                final double sale = (item['total_sale'] as num?)?.toDouble() ?? 0.0;
                final double received = (item['received_amount'] as num?)?.toDouble() ?? 0.0;
                final double balance = sale - received;

                return DataRow(
                  cells: [
                    DataCell(
                      Checkbox(
                        value: selectedCustomerIds.contains(id),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selectedCustomerIds.add(id);
                              if (selectedCustomerIds.length == customerSummary.length) {
                                selectAllCustomers = true;
                              }
                            } else {
                              selectedCustomerIds.remove(id);
                              selectAllCustomers = false;
                            }
                          });
                        },
                      ),
                    ),
                    DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(phone)),
                    DataCell(Text(sale.toStringAsFixed(2))),
                    DataCell(Text(received.toStringAsFixed(2), style: const TextStyle(color: Colors.green))),
                    DataCell(Text(balance.toStringAsFixed(2), style: TextStyle(color: balance > 0 ? Colors.red : Colors.green))),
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
