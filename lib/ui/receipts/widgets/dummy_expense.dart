class Expense {
  final int id;
  final String merchant;
  final int amount;
  final String category;
  final String date;
  final String notes;
  final String paymentMethod;

  const Expense({
    required this.id,
    required this.merchant,
    required this.amount,
    required this.category,
    required this.date,
    required this.notes,
    required this.paymentMethod,
  });

  String get amountText {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp$buf';
  }
}
