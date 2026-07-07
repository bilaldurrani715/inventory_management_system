class TrialBalanceRow {
  final String accountName;
  final double grossDebit;
  final double grossCredit;
  final double netDebit;
  final double netCredit;

  const TrialBalanceRow({
    required this.accountName,
    required this.grossDebit,
    required this.grossCredit,
    required this.netDebit,
    required this.netCredit,
  });
}
