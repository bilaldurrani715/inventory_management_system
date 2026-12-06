import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:intl/intl.dart';

class BatchAuditScreen extends StatefulWidget {
  const BatchAuditScreen({super.key});

  @override
  State<BatchAuditScreen> createState() => _BatchAuditScreenState();
}

class _BatchAuditScreenState extends State<BatchAuditScreen> {
  bool _loading = true;
  Map<String, dynamic>? _basicInfo;
  List<Map<String, dynamic>> _sales = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_basicInfo == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is int) {
        _loadData(args);
      } else {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadData(int batchId) async {
    final info = await StockBatchDao.getBatchBasicInfo(batchId);
    final sales = await StockBatchDao.getBatchSalesAudit(batchId);

    if (mounted) {
      setState(() {
        _basicInfo = info;
        _sales = sales;
        _loading = false;
      });
    }
  }

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString);
      return DateFormat('dd MMM yyyy, hh:mm a').format(date);
    } catch (e) {
      return isoString;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_basicInfo == null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context)?.batchAudit ?? 'Batch Audit')),
        body: Center(child: Text(AppLocalizations.of(context)?.batchNotFoundOrInvalidArguments ?? 'Batch not found or invalid arguments')),
      );
    }

    final double purchasedQty =
        (_basicInfo!['received_qty'] as num?)?.toDouble() ?? 0.0;
    final double remainingQtyDb =
        (_basicInfo!['remaining_qty'] as num?)?.toDouble() ?? 0.0;
    final double purchaseRate =
        (_basicInfo!['purchase_rate'] as num?)?.toDouble() ?? 0.0;
    final String baseUnit = _basicInfo!['base_unit']?.toString().trim() ?? '';

    double totalSold = 0;
    double totalRevenue = 0;
    double totalCost = 0;

    for (final sale in _sales) {
      final qty = (sale['quantity'] as num?)?.toDouble() ?? 0;
      final baseQty = (sale['base_quantity'] as num?)?.toDouble() ?? qty;
      totalSold += baseQty;
      totalRevenue += (sale['total_price'] as num?)?.toDouble() ?? 0;
      totalCost += baseQty * purchaseRate;
    }

    final double calculatedRemaining = purchasedQty - totalSold;
    final bool isDiscrepancy =
        (calculatedRemaining - remainingQtyDb).abs() > 0.001;

    final double totalProfit = totalRevenue - totalCost;
    final double stockValue = calculatedRemaining * purchaseRate;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)?.batchAudit ?? 'Batch Audit'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primary,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeaderSummary(purchasedQty, remainingQtyDb, baseUnit),
                const SizedBox(height: 16),
                _buildSalesList(baseUnit),
                const SizedBox(height: 16),
                _buildFooterSummary(
                  totalSold,
                  calculatedRemaining,
                  isDiscrepancy,
                  totalRevenue,
                  totalProfit,
                  stockValue,
                  baseUnit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSummary(double purchasedQty, double remainingQtyDb, String baseUnit) {
    return AppCard(
      padding: const EdgeInsets.all(16),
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
                      'Product: ${_basicInfo!['product_name'] ?? 'N/A'}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Container: ${_basicInfo!['container_no'] ?? '-'}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Rate: Rs ${_basicInfo!['purchase_rate']?.toString() ?? '0'}${baseUnit.isNotEmpty ? " / $baseUnit" : ""}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(_basicInfo!['received_at'] ?? ''),
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _infoChip(
                'Purchased',
                '${purchasedQty.toStringAsFixed(2)}${baseUnit.isNotEmpty ? " $baseUnit" : ""}',
                AppColors.primary,
              ),
              _infoChip(
                'Remaining (DB)',
                '${remainingQtyDb.toStringAsFixed(2)}${baseUnit.isNotEmpty ? " $baseUnit" : ""}',
                Colors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSalesList(String baseUnit) {
    if (_sales.isEmpty) {
      return AppCard(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Text(
              AppLocalizations.of(context)?.noSalesRecordedFromThisBatchYet ?? 'No sales recorded from this batch yet.',
              style: const TextStyle(color: Colors.black54),
            ),
          ),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Text(
              AppLocalizations.of(context)?.salesHistory ?? 'Sales History',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _sales.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
                final sale = _sales[index];
                final qty = (sale['quantity'] as num?)?.toDouble() ?? 0;
                final baseQty = (sale['base_quantity'] as num?)?.toDouble() ?? qty;
                final price = (sale['unit_price'] as num?)?.toDouble() ?? 0;
                final total = (sale['total_price'] as num?)?.toDouble() ?? 0;
                final sUnit = (sale['sale_unit'] != null && sale['sale_unit'].toString().trim().isNotEmpty)
                    ? sale['sale_unit'].toString().trim()
                    : (sale['base_unit']?.toString().trim() ?? '');
                final bUnit = (sale['base_unit'] != null && sale['base_unit'].toString().trim().isNotEmpty)
                    ? sale['base_unit'].toString().trim()
                    : baseUnit;
                final double purchaseRate = (_basicInfo!['purchase_rate'] as num?)?.toDouble() ?? 0.0;
                final double profit = total - (baseQty * purchaseRate);
                final bool hasConv = (qty != baseQty) && sUnit.isNotEmpty && bUnit.isNotEmpty && (sUnit != bUnit);

                final String qtyText = hasConv
                    ? 'Qty: ${qty.toStringAsFixed(2)} $sUnit (${baseQty.toStringAsFixed(2)} $bUnit) @ Rs ${CurrencyFormatter.format(price)}'
                    : 'Qty: ${qty.toStringAsFixed(2)}${sUnit.isNotEmpty ? " $sUnit" : ""} @ Rs ${CurrencyFormatter.format(price)}';

                return ListTile(
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          sale['customer_name'] ?? 'Unknown Customer',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Total: Rs ${CurrencyFormatter.format(total)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              qtyText,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Profit/Loss: Rs ${CurrencyFormatter.format(profit)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: profit >= 0 ? Colors.green : Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(sale['sale_date'] ?? ''),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildFooterSummary(
    double totalSold,
    double calculatedRemaining,
    bool isDiscrepancy,
    double totalRevenue,
    double totalProfit,
    double stockValue,
    String baseUnit,
  ) {
    final loc = AppLocalizations.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.totalQtySold ?? 'Total Qty Sold:',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                '${totalSold.toStringAsFixed(2)}${baseUnit.isNotEmpty ? " $baseUnit" : ""}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.totalRevenue ?? 'Total Revenue:',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Rs ${CurrencyFormatter.format(totalRevenue)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.totalProfitLoss ?? 'Total Profit/Loss:',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Rs ${CurrencyFormatter.format(totalProfit)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: totalProfit >= 0 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.stockValueAlt ?? 'Stock Value:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Rs ${CurrencyFormatter.format(stockValue)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.auditRemaining ?? 'Audit Remaining:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                '${calculatedRemaining.toStringAsFixed(2)}${baseUnit.isNotEmpty ? " $baseUnit" : ""}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: isDiscrepancy ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
          if (isDiscrepancy) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                AppLocalizations.of(context)?.warningDatabaseRemainingDiffersFromAuditCalculation ?? 'WARNING: Database remaining differs from audit calculation!',
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              icon: const Icon(Icons.build_circle_outlined, size: 18),
              label: Text(loc?.autoFixBatchRemainingStock ?? 'Auto-Fix Batch Remaining Stock'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onPressed: () async {
                final batchId = ModalRoute.of(context)?.settings.arguments as int?;
                if (batchId == null) return;
                setState(() => _loading = true);
                await ProductDao.reconcileAllProductStock(markUnsynced: true);
                await _loadData(batchId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(loc?.batchStockReconciledSuccessfully ?? 'Batch stock reconciled successfully!'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoChip(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
      ],
    );
  }
}
