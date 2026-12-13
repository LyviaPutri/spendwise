import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';

/// Hasil agregasi pemakaian anggaran dan pengeluaran pada satu periode (`YYYY-MM`).
class MonthlyBudgetOverview {
  final String periodMonthYear;
  final List<BudgetSummary> categorySummaries;

  /// Total seluruh kuota anggaran aktif pada periode ini (kartu "Total Anggaran").
  final double totalBudgetLimit;

  /// Total pemakaian khusus pada kategori yang memiliki batas anggaran.
  final double totalBudgetedSpent;

  /// Total seluruh pengeluaran aktif pada periode ini (termasuk kategori tanpa limit).
  final double totalAllExpenses;

  const MonthlyBudgetOverview({
    required this.periodMonthYear,
    required this.categorySummaries,
    required this.totalBudgetLimit,
    required this.totalBudgetedSpent,
    required this.totalAllExpenses,
  });

  /// Sisa total anggaran bulanan (`totalBudgetLimit - totalBudgetedSpent`).
  double get totalRemainingBudget => totalBudgetLimit - totalBudgetedSpent;

  /// Persentase pemakaian total anggaran bulanan (`0.0` s.d. `100.0+`).
  double get overallUsagePercentage {
    if (totalBudgetLimit <= 0.0) {
      return totalBudgetedSpent > 0.0 ? 100.0 : 0.0;
    }
    return (totalBudgetedSpent / totalBudgetLimit) * 100.0;
  }

  /// Rasio `0.0` s.d. `1.0` untuk progress bar utama di Layar A-03.
  double get overallProgressRatio =>
      (overallUsagePercentage / 100.0).clamp(0.0, 1.0);

  /// Daftar kategori yang baru menyentuh >= 80% dan belum pernah dikirim notifikasi.
  List<BudgetSummary> get pending80Alerts => categorySummaries
      .where((summary) => summary.shouldTrigger80Alert)
      .toList(growable: false);

  /// Daftar kategori yang sudah mencapai atau melampaui >= 100% kuota.
  List<BudgetSummary> get reached100Alerts => categorySummaries
      .where((summary) => summary.shouldTrigger100Alert)
      .toList(growable: false);
}

/// Use case lintas modul untuk menghitung pemakaian anggaran dari tabel `expenses`
/// dan `budget_limits` per kategori dan periode (`YYYY-MM`).
class CalculateBudgetUsageUseCase {
  const CalculateBudgetUsageUseCase();

  /// Menghitung ringkasan anggaran seluruh kategori aktif pada [periodMonthYear].
  ///
  /// Aturan filter:
  /// 1. Mengabaikan baris `budget_limits` dengan `isDeleted == true` (`is_deleted == 1`).
  /// 2. Hanya memproses `budget_limits` yang cocok dengan [periodMonthYear] (`YYYY-MM`).
  /// 3. Mengabaikan transaksi `expenses` yang dihapus (`is_deleted == 1`), baik
  ///    melalui [deletedExpenseIds] maupun callback [isExpenseDeleted].
  MonthlyBudgetOverview execute({
    required List<BudgetLimit> budgetLimits,
    required List<ExpenseModel> expenses,
    required String periodMonthYear,
    List<CategoryModel> categories = const <CategoryModel>[],
    Set<int> deletedExpenseIds = const <int>{},
    bool Function(ExpenseModel expense)? isExpenseDeleted,
  }) {
    final String normalizedPeriod = periodMonthYear.trim();

    // Index kategori untuk melengkapi nama/ikon/warna jika belum ter-JOIN
    final Map<int, CategoryModel> categoryMap = <int, CategoryModel>{
      for (final category in categories)
        if (category.id != null) category.id!: category,
    };

    // 1. Saring pengeluaran aktif pada periode target & kelompokkan per categoryId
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

    // 2. Kalkulasi BudgetSummary untuk setiap batas anggaran aktif di periode target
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

    // Urutkan persentase tertinggi di atas agar kategori kritis langsung terlihat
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

  /// Menghitung ringkasan untuk satu kategori spesifik (berguna saat validasi
  /// cepat sesudah transaksi baru masuk dari Form atau Notifikasi GoPay).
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

  /// Mengekstrak periode `'YYYY-MM'` dari string tanggal ISO-8601 (`expense_date`).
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