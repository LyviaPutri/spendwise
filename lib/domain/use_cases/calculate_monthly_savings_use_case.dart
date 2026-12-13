import 'package:spendwise/domain/models/budget_limit_model.dart';

class MonthlySavings {
  final String period;
  final double totalLimit;
  final double totalSpent;

  const MonthlySavings({
    required this.period,
    required this.totalLimit,
    required this.totalSpent,
  });

  double get saved => totalLimit - totalSpent;

  bool get hasSavings => totalLimit > 0 && saved > 0;
}

class CalculateMonthlySavingsUseCase {
  const CalculateMonthlySavingsUseCase();

  MonthlySavings execute({
    required String period,
    required List<BudgetLimit> budgets,
    required Map<int, double> spentByCategory,
  }) {
    double limit = 0.0;
    double spent = 0.0;
    for (final b in budgets) {
      if (b.isDeleted) continue;
      if (b.periodMonthYear.trim() != period) continue;
      limit += b.monthlyLimit;
      spent += spentByCategory[b.categoryId] ?? 0.0;
    }
    return MonthlySavings(
      period: period,
      totalLimit: limit,
      totalSpent: spent,
    );
  }
}