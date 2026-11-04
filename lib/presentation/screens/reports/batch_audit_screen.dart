import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';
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

    double totalSold = 0;
    double totalRevenue = 0;

    for (final sale in _sales) {
      totalSold += (sale['quantity'] as num?)?.toDouble() ?? 0;
      totalRevenue += (sale['total_price'] as num?)?.toDouble() ?? 0;
    }

    final double calculatedRemaining = purchasedQty - totalSold;
    final bool isDiscrepancy =
        (calculatedRemaining - remainingQtyDb).abs() > 0.001;

    final double totalCost = totalSold * purchaseRate;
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
                _buildHeaderSummary(purchasedQty, remainingQtyDb),
                const SizedBox(height: 16),
                _buildSalesList(),
                const SizedBox(height: 16),
                _buildFooterSummary(
                  totalSold,
                  calculatedRemaining,
                  isDiscrepancy,
                  totalRevenue,
                  totalProfit,
                  stockValue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSummary(double purchasedQty, double remainingQtyDb) {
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
                    'Rate: Rs ${_basicInfo!['purchase_rate']?.toString() ?? '0'}',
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
                purchasedQty.toStringAsFixed(2),
                AppColors.primary,
              ),
              _infoChip(
                'Remaining (DB)',
                remainingQtyDb.toStringAsFixed(2),
                Colors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSalesList() {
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
                final price = (sale['unit_price'] as num?)?.toDouble() ?? 0;
                final total = (sale['total_price'] as num?)?.toDouble() ?? 0;
                final double purchaseRate = (_basicInfo!['purchase_rate'] as num?)?.toDouble() ?? 0.0;
                final double profit = total - (qty * purchaseRate);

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
                              'Qty: ${qty.toStringAsFixed(2)} @ Rs ${CurrencyFormatter.format(price)}',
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
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)?.totalQtySold ?? 'Total Qty Sold:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                totalSold.toStringAsFixed(2),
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
                style: TextStyle(fontWeight: FontWeight.w500),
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
                style: TextStyle(fontWeight: FontWeight.w500),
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
                style: TextStyle(fontWeight: FontWeight.bold),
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
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                calculatedRemaining.toStringAsFixed(2),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: isDiscrepancy ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
          if (isDiscrepancy)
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
