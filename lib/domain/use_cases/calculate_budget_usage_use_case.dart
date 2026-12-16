import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';

class MonthlyBudgetOverview {
  final String periodMonthYear;
  final List<BudgetSummary> categorySummaries;

  final double totalBudgetLimit;

  final double totalBudgetedSpent;

  final double totalAllExpenses;

  const MonthlyBudgetOverview({
    required this.periodMonthYear,
    required this.categorySummaries,
    required this.totalBudgetLimit,
    required this.totalBudgetedSpent,
    required this.totalAllExpenses,
  });

  double get totalRemainingBudget => totalBudgetLimit - totalBudgetedSpent;

  double get overallUsagePercentage {
    if (totalBudgetLimit <= 0.0) {
      return totalBudgetedSpent > 0.0 ? 100.0 : 0.0;
    }
    return (totalBudgetedSpent / totalBudgetLimit) * 100.0;
  }

  double get overallProgressRatio =>
      (overallUsagePercentage / 100.0).clamp(0.0, 1.0);

  List<BudgetSummary> get pending80Alerts => categorySummaries
      .where((summary) => summary.shouldTrigger80Alert)
      .toList(growable: false);

  List<BudgetSummary> get reached100Alerts => categorySummaries
      .where((summary) => summary.shouldTrigger100Alert)
      .toList(growable: false);
}

class CalculateBudgetUsageUseCase {
  const CalculateBudgetUsageUseCase();

  MonthlyBudgetOverview execute({
    required List<BudgetLimit> budgetLimits,
    required List<ExpenseModel> expenses,
    required String periodMonthYear,
    List<CategoryModel> categories = const <CategoryModel>[],
    Set<int> deletedExpenseIds = const <int>{},
    bool Function(ExpenseModel expense)? isExpenseDeleted,
  }) {
    final String normalizedPeriod = periodMonthYear.trim();

    final Map<int, CategoryModel> categoryMap = <int, CategoryModel>{
      for (final category in categories)
        if (category.id != null) category.id!: category,
    };

    final Map<int, double> spentPerCategory = <int, double>{};
    double totalAllExpenses = 0.0;

    for (final expense in expenses) {
      final bool deletedById =
          expense.id != null && deletedExpenseIds.contains(expense.id);
      final bool deletedByPredicate =
          isExpenseDeleted != null && isExpenseDeleted(expense);

      if (deletedById || deletedByPredicate) {
        continue;
      }

      final String? expensePeriod = extractPeriodMonthYear(expense.expenseDate);
      if (expensePeriod != normalizedPeriod) {
        continue;
      }

      final double amount = expense.amount < 0.0 ? 0.0 : expense.amount;
      totalAllExpenses += amount;
      spentPerCategory[expense.categoryId] =
          (spentPerCategory[expense.categoryId] ?? 0.0) + amount;
    }

    final List<BudgetSummary> summaries = <BudgetSummary>[];
    double totalBudgetLimit = 0.0;
    double totalBudgetedSpent = 0.0;

    for (final limit in budgetLimits) {
      if (limit.isDeleted) continue;
      if (limit.periodMonthYear.trim() != normalizedPeriod) continue;

      final CategoryModel? matchedCategory = categoryMap[limit.categoryId];
      final BudgetLimit enrichedLimit = limit.copyWith(
        categoryName: limit.categoryName ?? matchedCategory?.name,
        categoryIcon: limit.categoryIcon ?? matchedCategory?.iconName,
        categoryColor: limit.categoryColor ?? matchedCategory?.colorHex,
      );

      final double spent = spentPerCategory[limit.categoryId] ?? 0.0;
      final BudgetSummary summary = BudgetSummary.calculate(
        budgetLimit: enrichedLimit,
        spentAmount: spent,
      );

      summaries.add(summary);
      totalBudgetLimit += enrichedLimit.monthlyLimit;
      totalBudgetedSpent += summary.spentAmount;
    }

    summaries.sort(
      (a, b) => b.usagePercentage.compareTo(a.usagePercentage),
    );

    return MonthlyBudgetOverview(
      periodMonthYear: normalizedPeriod,
      categorySummaries: List<BudgetSummary>.unmodifiable(summaries),
      totalBudgetLimit: totalBudgetLimit,
      totalBudgetedSpent: totalBudgetedSpent,
      totalAllExpenses: totalAllExpenses,
    );
  }

  BudgetSummary calculateForSingleBudget({
    required BudgetLimit budgetLimit,
    required List<ExpenseModel> expenses,
    Set<int> deletedExpenseIds = const <int>{},
    bool Function(ExpenseModel expense)? isExpenseDeleted,
  }) {
    final String normalizedPeriod = budgetLimit.periodMonthYear.trim();
    double spent = 0.0;

    for (final expense in expenses) {
      if (expense.categoryId != budgetLimit.categoryId) continue;

      final bool deletedById =
          expense.id != null && deletedExpenseIds.contains(expense.id);
      final bool deletedByPredicate =
          isExpenseDeleted != null && isExpenseDeleted(expense);

      if (deletedById || deletedByPredicate) continue;

      final String? expensePeriod = extractPeriodMonthYear(expense.expenseDate);
      if (expensePeriod != normalizedPeriod) continue;

      spent += expense.amount < 0.0 ? 0.0 : expense.amount;
    }

    return BudgetSummary.calculate(
      budgetLimit: budgetLimit,
      spentAmount: spent,
    );
  }

  static String? extractPeriodMonthYear(String isoDate) {
    final String trimmed = isoDate.trim();
    if (trimmed.isEmpty) return null;

    final RegExp prefixPattern = RegExp(r'^(\d{4}-\d{2})');
    final Match? match = prefixPattern.firstMatch(trimmed);
    if (match != null) {
      return match.group(1);
    }

    final DateTime? parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;

    final String year = parsed.year.toString().padLeft(4, '0');
    final String month = parsed.month.toString().padLeft(2, '0');
    return '$year-$month';
  }
}