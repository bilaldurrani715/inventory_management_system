class DirectSale {
  final int? id;
  final String supplierName;
  final String customerName;
  final String productName;
  final int quantity;
  final double buyPrice;
  final double salePrice;
  final double totalBuy;
  final double totalSale;
  final double profit;
  final DateTime createdAt;

  DirectSale({
    this.id,
    required this.supplierName,
    required this.customerName,
    required this.productName,
    required this.quantity,
    required this.buyPrice,
    required this.salePrice,
    required this.createdAt,
  })  : totalBuy = quantity * buyPrice,
        totalSale = quantity * salePrice,
        profit = (quantity * salePrice) - (quantity * buyPrice);

  Map<String, dynamic> toMap() => {
    'id': id,
    'supplier_name': supplierName,
    'customer_name': customerName,
    'product_name': productName,
    'quantity': quantity,
    'buy_price': buyPrice,
    'sale_price': salePrice,
    'total_buy': totalBuy,
    'total_sale': totalSale,
    'profit': profit,
    'created_at': createdAt.toIso8601String(),
  };

  factory DirectSale.fromMap(Map<String, dynamic> map) => DirectSale(
    id: map['id'],
    supplierName: map['supplier_name'],
    customerName: map['customer_name'],
    productName: map['product_name'],
    quantity: map['quantity'],
    buyPrice: map['buy_price'],
    salePrice: map['sale_price'],
    createdAt: DateTime.parse(map['created_at']),
  );
}
