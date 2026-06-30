class DailyExpense {
  final int? id;
  final int businessId;
  final String title;
  final String category;
  final double amount;
  final String? note;
  final DateTime expenseDate;
  final DateTime createdAt;

  const DailyExpense({
    this.id,
    required this.businessId,
    required this.title,
    required this.category,
    required this.amount,
    this.note,
    required this.expenseDate,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'business_id': businessId,
    'title': title,
    'category': category,
    'amount': amount,
    'note': note,
    'expense_date': expenseDate.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
  };

  factory DailyExpense.fromMap(Map<String, dynamic> map) {
    return DailyExpense(
      id: map['id'],
      businessId: map['business_id'] ?? 1, // fallback
      title: map['title'],
      category: map['category'],
      amount: map['amount'],
      note: map['note'],
      expenseDate: DateTime.parse(map['expense_date']),
      createdAt: DateTime.parse(map['created_at']),
    );
  }
}
