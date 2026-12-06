import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/page_header.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

enum BatchReportPeriod {
  today,
  week,
  month,
  year,
  allTime,
  custom,
}

class SupplierBatchReportScreen extends StatefulWidget {
  final Map<String, dynamic>? party;

  const SupplierBatchReportScreen({
    super.key,
    this.party,
  });

  @override
  State<SupplierBatchReportScreen> createState() =>
      _SupplierBatchReportScreenState();
}

class _SupplierBatchReportScreenState extends State<SupplierBatchReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  Map<String, dynamic>? _party;
  bool _loading = true;
  BatchReportPeriod _selectedPeriod = BatchReportPeriod.allTime;
  DateTimeRange? _customRange;

  List<Map<String, dynamic>> _rawReportData = [];
  List<Map<String, dynamic>> _filteredReportData = [];

  // Summary Metrics
  int _totalBatchesCount = 0;
  double _totalQuantity = 0.0;
  double _totalAmount = 0.0;
  int _uniqueProductsCount = 0;

  @override
  void initState() {
    super.initState();
    _party = widget.party;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_party == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        _party = args;
        _loadReport();
      } else if (args is int) {
        PartyDao.getById(args).then((p) {
          if (mounted && p != null) {
            setState(() => _party = p);
            _loadReport();
          }
        });
      }
    } else {
      if (_rawReportData.isEmpty && _loading) {
        _loadReport();
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  (DateTime?, DateTime?) _getDateRangeForPeriod() {
    final now = DateTime.now();

    switch (_selectedPeriod) {
      case BatchReportPeriod.today:
        final start = DateTime(now.year, now.month, now.day, 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end);

      case BatchReportPeriod.week:
        // Week starting Monday
        final weekday = now.weekday; // 1 = Monday, 7 = Sunday
        final start = DateTime(now.year, now.month, now.day - (weekday - 1), 0, 0, 0);
        final end = DateTime(now.year, now.month, now.day + (7 - weekday), 23, 59, 59);
        return (start, end);

      case BatchReportPeriod.month:
        final start = DateTime(now.year, now.month, 1, 0, 0, 0);
        final nextMonth = DateTime(now.year, now.month + 1, 1);
        final end = nextMonth.subtract(const Duration(seconds: 1));
        return (start, end);

      case BatchReportPeriod.year:
        final start = DateTime(now.year, 1, 1, 0, 0, 0);
        final end = DateTime(now.year, 12, 31, 23, 59, 59);
        return (start, end);

      case BatchReportPeriod.custom:
        if (_customRange != null) {
          final start = DateTime(
            _customRange!.start.year,
            _customRange!.start.month,
            _customRange!.start.day,
            0,
            0,
            0,
          );
          final end = DateTime(
            _customRange!.end.year,
            _customRange!.end.month,
            _customRange!.end.day,
            23,
            59,
            59,
          );
          return (start, end);
        }
        return (null, null);

      case BatchReportPeriod.allTime:
        return (null, null);
    }
  }

  String _getPeriodLabel() {
    final now = DateTime.now();
    switch (_selectedPeriod) {
      case BatchReportPeriod.today:
        return 'Today (${DateFormat('dd MMM yyyy').format(now)})';
      case BatchReportPeriod.week:
        final (start, end) = _getDateRangeForPeriod();
        if (start != null && end != null) {
          return 'This Week (${DateFormat('dd MMM').format(start)} - ${DateFormat('dd MMM yyyy').format(end)})';
        }
        return 'This Week';
      case BatchReportPeriod.month:
        return 'This Month (${DateFormat('MMMM yyyy').format(now)})';
      case BatchReportPeriod.year:
        return 'This Year (${now.year})';
      case BatchReportPeriod.custom:
        if (_customRange != null) {
          return '${DateFormat('dd-MM-yyyy').format(_customRange!.start)} to ${DateFormat('dd-MM-yyyy').format(_customRange!.end)}';
        }
        return 'Custom Period';
      case BatchReportPeriod.allTime:
        return 'All Time';
    }
  }

  Future<void> _loadReport() async {
    if (_party == null) {
      setState(() => _loading = false);
      return;
    }

    setState(() => _loading = true);

    final (fromDate, toDate) = _getDateRangeForPeriod();
    final data = await PartyDao.getSupplierBatchPurchasesReport(
      partyId: _party!['id'],
      from: fromDate,
      to: toDate,
    );

    if (!mounted) return;

    _rawReportData = data;
    _applySearchFilter();
    _recalculateMetrics();

    setState(() => _loading = false);
  }

  void _applySearchFilter() {
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) {
      _filteredReportData = List.from(_rawReportData);
    } else {
      _filteredReportData = _rawReportData.where((item) {
        final product = (item['product_name'] ?? '').toString().toLowerCase();
        final batch = (item['container_batch'] ?? '').toString().toLowerCase();
        final supplier = (item['supplier_name'] ?? '').toString().toLowerCase();
        return product.contains(query) ||
            batch.contains(query) ||
            supplier.contains(query);
      }).toList();
    }
  }

  void _recalculateMetrics() {
    final Set<String> uniqueBatches = {};
    final Set<int> uniqueProductIds = {};
    double totalQty = 0.0;
    double totalAmt = 0.0;

    for (final item in _filteredReportData) {
      final batchNo = item['container_batch']?.toString().trim() ?? '';
      if (batchNo.isNotEmpty && batchNo != '-') {
        uniqueBatches.add(batchNo);
      } else {
        final bId = item['batch_id']?.toString() ??
            item['transaction_id']?.toString() ??
            '';
        uniqueBatches.add(bId);
      }

      final pId = item['product_id'] as int? ?? 0;
      if (pId > 0) uniqueProductIds.add(pId);

      totalQty += (item['quantity'] as num?)?.toDouble() ?? 0.0;
      totalAmt += (item['total_price'] as num?)?.toDouble() ?? 0.0;
    }

    _totalBatchesCount = uniqueBatches.length;
    _uniqueProductsCount = uniqueProductIds.length;
    _totalQuantity = totalQty;
    _totalAmount = totalAmt;
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
      helpText: 'Select Custom Date Range',
      confirmText: 'APPLY',
      cancelText: 'CANCEL',
    );

    if (picked != null) {
      setState(() {
        _selectedPeriod = BatchReportPeriod.custom;
        _customRange = picked;
      });
      _loadReport();
    }
  }

  String _formatDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    try {
      final dt = DateTime.parse(rawDate);
      return DateFormat('dd MMM yyyy').format(dt);
    } catch (_) {
      return rawDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final showSidebar = MediaQuery.of(context).size.width >= 900;
    final supplierName = _party?['name'] ?? 'Supplier';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: showSidebar
          ? null
          : AppBar(
              title: const Text(
                'Supplier Batch Report',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              elevation: 0,
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
            ),
      drawer: showSidebar
          ? null
          : const Sidebar(activeRoute: AppRoutes.partyLedger),
      body: Row(
        children: [
          if (showSidebar) const Sidebar(activeRoute: AppRoutes.partyLedger),
          Expanded(
            child: Column(
              children: [
                if (showSidebar)
                  PageHeader(
                    title: loc?.supplierBatchReport ?? 'Supplier Batch Report',
                    subtitle: '${loc?.trackBatchesQuantitiesPurchases ?? "Track batches, quantities & purchases from"} $supplierName',
                    actions: _headerActions(context),
                  ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!showSidebar) ...[
                                _mobileHeader(supplierName),
                                const SizedBox(height: 16),
                              ],
                              _buildSupplierCard(supplierName),
                              const SizedBox(height: 16),
                              _buildPeriodFilterBar(),
                              const SizedBox(height: 16),
                              _buildSummaryKpiCards(),
                              const SizedBox(height: 16),
                              _buildSearchAndTableCard(),
                            ],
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

  Widget _mobileHeader(String supplierName) {
    final loc = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                supplierName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                loc?.batchAndPurchaseSummary ?? 'Batch & Purchase Summary',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: _headerActions(context),
        ),
      ],
    );
  }

  List<Widget> _headerActions(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return [
      IconButton(
        tooltip: loc?.refresh ?? 'Refresh',
        icon: const Icon(Icons.refresh),
        onPressed: _loadReport,
      ),
      IconButton(
        tooltip: loc?.printPdfReport ?? 'Print PDF Report',
        icon: const Icon(Icons.print, color: Color(0xFF1E293B)),
        onPressed: _rawReportData.isEmpty
            ? null
            : () async {
                await PdfService.generateSupplierBatchReportPdf(
                  party: _party!,
                  reportData: _filteredReportData,
                  periodLabel: _getPeriodLabel(),
                  context: context,
                  share: false,
                );
              },
      ),
      IconButton(
        tooltip: loc?.sharePdfReport ?? 'Share PDF Report',
        icon: const Icon(Icons.share, color: Color(0xFF1152D4)),
        onPressed: _rawReportData.isEmpty
            ? null
            : () async {
                await PdfService.generateSupplierBatchReportPdf(
                  party: _party!,
                  reportData: _filteredReportData,
                  periodLabel: _getPeriodLabel(),
                  context: context,
                  share: true,
                );
              },
      ),
    ];
  }

  Widget _buildSupplierCard(String supplierName) {
    final phone = _party?['phone']?.toString() ?? '-';
    final address = _party?['address']?.toString() ?? '-';

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1152D4).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.store_mall_directory_rounded,
              color: Color(0xFF1152D4),
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  supplierName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.phone_outlined, size: 14, color: Colors.black54),
                        const SizedBox(width: 4),
                        Text(phone, style: const TextStyle(fontSize: 13, color: Colors.black54)),
                      ],
                    ),
                    if (address != '-')
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_outlined, size: 14, color: Colors.black54),
                          const SizedBox(width: 4),
                          Text(address, style: const TextStyle(fontSize: 13, color: Colors.black54)),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Text(
              _getPeriodLabel(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1D4ED8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodFilterBar() {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.filter_list_rounded, size: 18, color: Colors.black54),
            const SizedBox(width: 8),
            const Text(
              'Period:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(width: 12),
            _periodChip('Today', BatchReportPeriod.today),
            const SizedBox(width: 8),
            _periodChip('This Week', BatchReportPeriod.week),
            const SizedBox(width: 8),
            _periodChip('This Month', BatchReportPeriod.month),
            const SizedBox(width: 8),
            _periodChip('This Year', BatchReportPeriod.year),
            const SizedBox(width: 8),
            _periodChip('All Time', BatchReportPeriod.allTime),
            const SizedBox(width: 8),
            ActionChip(
              avatar: Icon(
                Icons.date_range,
                size: 16,
                color: _selectedPeriod == BatchReportPeriod.custom
                    ? Colors.white
                    : const Color(0xFF1152D4),
              ),
              label: Text(
                _selectedPeriod == BatchReportPeriod.custom && _customRange != null
                    ? '${DateFormat('dd/MM').format(_customRange!.start)} - ${DateFormat('dd/MM').format(_customRange!.end)}'
                    : 'Custom Range',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _selectedPeriod == BatchReportPeriod.custom
                      ? Colors.white
                      : const Color(0xFF1152D4),
                ),
              ),
              backgroundColor: _selectedPeriod == BatchReportPeriod.custom
                  ? const Color(0xFF1152D4)
                  : Colors.grey.shade100,
              onPressed: _pickCustomRange,
            ),
          ],
        ),
      ),
    );
  }

  Widget _periodChip(String label, BatchReportPeriod period) {
    final isSelected = _selectedPeriod == period;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : Colors.black87,
      ),
      selectedColor: const Color(0xFF1152D4),
      backgroundColor: Colors.grey.shade100,
      showCheckmark: false,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedPeriod = period;
          });
          _loadReport();
        }
      },
    );
  }

  Widget _buildSummaryKpiCards() {
    final loc = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 700;
        final count = isWide ? 4 : 2;

        return GridView.count(
          crossAxisCount: count,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: isWide ? 2.2 : 1.7,
          children: [
            _kpiCard(
              title: loc?.totalBatchesContainers ?? 'Total Batches / Containers',
              value: '$_totalBatchesCount ${loc?.batches ?? "Batches"}',
              icon: Icons.inventory_2_outlined,
              color: const Color(0xFF4F46E5),
              bgColor: const Color(0xFFEEF2FF),
            ),
            _kpiCard(
              title: loc?.totalQuantityBought ?? 'Total Quantity Bought',
              value: _totalQuantity.toStringAsFixed(2),
              icon: Icons.scale_outlined,
              color: const Color(0xFF0284C7),
              bgColor: const Color(0xFFE0F2FE),
            ),
            _kpiCard(
              title: loc?.totalPurchaseAmount ?? 'Total Purchase Amount',
              value: 'Rs ${CurrencyFormatter.format(_totalAmount)}',
              icon: Icons.payments_outlined,
              color: const Color(0xFF059669),
              bgColor: const Color(0xFFECFDF5),
            ),
            _kpiCard(
              title: loc?.uniqueProducts ?? 'Unique Products',
              value: '$_uniqueProductsCount ${loc?.items ?? "Items"}',
              icon: Icons.category_outlined,
              color: const Color(0xFFD97706),
              bgColor: const Color(0xFFFFFBEB),
            ),
          ],
        );
      },
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndTableCard() {
    final loc = AppLocalizations.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: loc?.searchByProductNameOrBatchContainer ?? 'Search by product name or batch/container...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _applySearchFilter();
                                _recalculateMetrics();
                              });
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                  onChanged: (_) {
                    setState(() {
                      _applySearchFilter();
                      _recalculateMetrics();
                    });
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_filteredReportData.length} records',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_filteredReportData.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 48),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'No purchases or batches found for this period',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          else
            _buildDataTable(),
        ],
      ),
    );
  }

  Widget _buildDataTable() {
    final loc = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
              dataRowMinHeight: 44,
              dataRowMaxHeight: 52,
              horizontalMargin: 12,
              columnSpacing: 20,
              columns: [
                const DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text(loc?.dateCaps ?? 'DATE', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text(loc?.supplierCaps ?? 'SUPPLIER', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text(loc?.containerBatchCaps ?? 'CONTAINER / BATCH', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text(loc?.productNameCaps ?? 'PRODUCT NAME', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(numeric: true, label: Text(loc?.qtyCaps ?? 'QTY', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(numeric: true, label: Text(loc?.unitPriceCaps ?? 'UNIT PRICE', style: const TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(numeric: true, label: Text(loc?.totalPriceCaps ?? 'TOTAL PRICE', style: const TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: [
                ...List<DataRow>.generate(_filteredReportData.length, (index) {
                  final item = _filteredReportData[index];
                  final date = _formatDate(item['transaction_date']?.toString());
                  final supplier = item['supplier_name']?.toString() ?? '-';
                  final containerBatch = item['container_batch']?.toString() ?? '-';
                  final productName = item['product_name']?.toString() ?? '-';
                  final qty = (item['quantity'] as num?)?.toDouble() ?? 0.0;
                  final unit = item['unit']?.toString() ?? '';
                  final unitPrice = (item['unit_price'] as num?)?.toDouble() ?? 0.0;
                  final totalPrice = (item['total_price'] as num?)?.toDouble() ?? 0.0;

                  final vehicleNo = item['vehicle_no']?.toString().trim() ?? '';
                  final displayBatch = vehicleNo.isNotEmpty ? '$containerBatch\nVeh: $vehicleNo' : containerBatch;

                  return DataRow(
                    color: WidgetStateProperty.resolveWith<Color?>(
                      (Set<WidgetState> states) {
                        return index.isEven ? Colors.white : const Color(0xFFF8FAFC);
                      },
                    ),
                    cells: [
                      DataCell(Text('${index + 1}')),
                      DataCell(Text(date, style: const TextStyle(fontSize: 13))),
                      DataCell(Text(supplier, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            displayBatch,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF3730A3),
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          productName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          unit.isNotEmpty ? '${qty.toStringAsFixed(2)} $unit' : qty.toStringAsFixed(2),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(
                        Text('Rs ${CurrencyFormatter.format(unitPrice)}'),
                      ),
                      DataCell(
                        Text(
                          'Rs ${CurrencyFormatter.format(totalPrice)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
                // Total Summary Row
                DataRow(
                  color: WidgetStateProperty.all(const Color(0xFFE2E8F0)),
                  cells: [
                    const DataCell(Text('')),
                    const DataCell(Text('')),
                    const DataCell(Text('')),
                    const DataCell(
                      Text(
                        'TOTAL',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataCell(
                      Text(
                        '$_uniqueProductsCount Items',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataCell(
                      Text(
                        _totalQuantity.toStringAsFixed(2),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const DataCell(Text('')),
                    DataCell(
                      Text(
                        'Rs ${CurrencyFormatter.format(_totalAmount)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
