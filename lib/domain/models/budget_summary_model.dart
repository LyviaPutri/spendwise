import 'budget_limit_model.dart';

enum BudgetThresholdStatus {
  safe,
  nearLimit,
  limitReached,
}

extension BudgetThresholdStatusX on BudgetThresholdStatus {
  String get label {
    switch (this) {
      case BudgetThresholdStatus.safe:
        return 'Aman';
      case BudgetThresholdStatus.nearLimit:
        return 'Hampir habis';
      case BudgetThresholdStatus.limitReached:
        return 'Batas tercapai';
    }
  }
}

class BudgetSummary {
  final BudgetLimit budgetLimit;
  final double spentAmount;
  final double remainingAmount;
  final double usagePercentage;
  final BudgetThresholdStatus status;

  const BudgetSummary({
    required this.budgetLimit,
    required this.spentAmount,
    required this.remainingAmount,
    required this.usagePercentage,
    required this.status,
  });

  factory BudgetSummary.calculate({
    required BudgetLimit budgetLimit,
    required double spentAmount,
  }) {
    final double safeSpent = spentAmount < 0.0 ? 0.0 : spentAmount;
    final double limit = budgetLimit.monthlyLimit;
    final double remaining = limit - safeSpent;

    final double percentage;
    if (limit <= 0.0) {
      percentage = safeSpent > 0.0 ? 100.0 : 0.0;
    } else {
      percentage = (safeSpent / limit) * 100.0;
    }

    final BudgetThresholdStatus evaluatedStatus;
    if (percentage >= 100.0) {
      evaluatedStatus = BudgetThresholdStatus.limitReached;
    } else if (percentage >= 80.0) {
      evaluatedStatus = BudgetThresholdStatus.nearLimit;
    } else {
      evaluatedStatus = BudgetThresholdStatus.safe;
    }

    return BudgetSummary(
      budgetLimit: budgetLimit,
      spentAmount: safeSpent,
      remainingAmount: remaining,
      usagePercentage: percentage,
      status: evaluatedStatus,
    );
  }

  double get monthlyLimit => budgetLimit.monthlyLimit;

  double get remainingQuotaClamped =>
      remainingAmount < 0.0 ? 0.0 : remainingAmount;

  double get overBudgetAmount =>
      spentAmount > monthlyLimit ? spentAmount - monthlyLimit : 0.0;

  double get progressRatio => (usagePercentage / 100.0).clamp(0.0, 1.0);

  int get roundedPercentage => usagePercentage.round();

  bool get isSafe => status == BudgetThresholdStatus.safe;
  bool get isNearLimit => status == BudgetThresholdStatus.nearLimit;
  bool get isLimitReached => status == BudgetThresholdStatus.limitReached;

  bool get shouldTrigger80Alert =>
      usagePercentage >= 80.0 && !budgetLimit.alert80Sent;

  bool get shouldTrigger100Alert => usagePercentage >= 100.0;
}