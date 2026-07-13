import sys

path = r'd:\RND projects\StudioProjects\inventory_management_system\lib\presentation\screens\reports\batch_audit_screen.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# build() modifications
old_build = '''    final double purchasedQty =
        (_basicInfo!['received_qty'] as num?)?.toDouble() ?? 0.0;
    final double remainingQtyDb =
        (_basicInfo!['remaining_qty'] as num?)?.toDouble() ?? 0.0;

    double totalSold = 0;
    double totalRevenue = 0;

    for (final sale in _sales) {
      totalSold += (sale['quantity'] as num?)?.toDouble() ?? 0;
      totalRevenue += (sale['total_price'] as num?)?.toDouble() ?? 0;
    }

    final double calculatedRemaining = purchasedQty - totalSold;
    final bool isDiscrepancy =
        (calculatedRemaining - remainingQtyDb).abs() > 0.001;

    return Scaffold('''

new_build = '''    final double purchasedQty =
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

    return Scaffold('''

content = content.replace(old_build, new_build)

# Update footer call
content = content.replace(
    '''            _buildFooterSummary(
              totalSold,
              calculatedRemaining,
              isDiscrepancy,
              totalRevenue,
            ),''',
    '''            _buildFooterSummary(
              totalSold,
              calculatedRemaining,
              isDiscrepancy,
              totalRevenue,
              totalProfit,
              stockValue,
            ),'''
)

# _buildSalesList modification
old_sales_list = '''                final total = (sale['total_price'] as num?)?.toDouble() ?? 0;

                return ListTile('''
new_sales_list = '''                final total = (sale['total_price'] as num?)?.toDouble() ?? 0;
                final double purchaseRate = (_basicInfo!['purchase_rate'] as num?)?.toDouble() ?? 0.0;
                final double profit = total - (qty * purchaseRate);

                return ListTile('''
content = content.replace(old_sales_list, new_sales_list)

old_subtitle = '''                      Expanded(
                        child: Text(
                          'Qty: ${qty.toStringAsFixed(2)} @ Rs ${price.toStringAsFixed(2)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(sale['sale_date'] ?? ''),
                        style: const TextStyle(fontSize: 12),
                      ),'''

new_subtitle = '''                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Qty: ${qty.toStringAsFixed(2)} @ Rs ${price.toStringAsFixed(2)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Profit/Loss: Rs ${profit.toStringAsFixed(0)}',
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
                      ),'''

content = content.replace(old_subtitle, new_subtitle)

# _buildFooterSummary modification
old_footer = '''  Widget _buildFooterSummary(
    double totalSold,
    double calculatedRemaining,
    bool isDiscrepancy,
    double totalRevenue,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Qty Sold:',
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
              const Text(
                'Total Revenue:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Rs ${totalRevenue.toStringAsFixed(0)}',

                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const Divider(height: 24),'''

new_footer = '''  Widget _buildFooterSummary(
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
              const Text(
                'Total Qty Sold:',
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
              const Text(
                'Total Revenue:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Rs ${totalRevenue.toStringAsFixed(0)}',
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
              const Text(
                'Total Profit/Loss:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                'Rs ${totalProfit.toStringAsFixed(0)}',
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
              const Text(
                'Stock Value:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Rs ${stockValue.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),'''

content = content.replace(old_footer, new_footer)

with open(path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Replaced successfully")
