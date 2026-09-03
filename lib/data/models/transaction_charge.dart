class TransactionCharge {
  final String type;
  final double amount;
  final String borneBy; // 'company' (default) | 'supplier'

  TransactionCharge({
    required this.type,
    required this.amount,
    this.borneBy = 'company',
  });
}

