import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/data/services/budget_notification_service.dart';

/// 4 status standar layar pemuat data SpendWise.
enum BudgetUiState {
  loading,
  error,
  empty,
  data,
}

/// Tingkat peringatan ambang batas anggaran (FR-21).
enum BudgetAlertLevel {
  warning80,
  exceeded100,
}

/// Tingkat intensitas pengeluaran harian pada Kalender Heatmap (FR-19).
enum HeatmapIntensity {
  none,
  low,
  medium,
  high,
}

/// Model event peringatan yang siap dikonsumsi oleh modal A-04 maupun
/// notifikasi lokal channel `spendwise_budget_warning`.
class BudgetThresholdAlert {
  final int budgetId;
  final int categoryId;
  final String categoryName;
  final String periodMonthYear;
  final double monthlyLimit;
  final double spentAmount;
  final double usagePercentage;
  final BudgetAlertLevel level;

  const BudgetThresholdAlert({
    required this.budgetId,
    required this.categoryId,
    required this.categoryName,
    required this.periodMonthYear,
    required this.monthlyLimit,
    required this.spentAmount,
    required this.usagePercentage,
    required this.level,
  });

  bool get isExceeded => level == BudgetAlertLevel.exceeded100;

  String get statusLabel => isExceeded
      ? BudgetThresholdStatus.limitReached.label
      : BudgetThresholdStatus.nearLimit.label;
}

/// Ringkasan pengeluaran harian untuk satu tanggal pada Kalender Heatmap (A-05).
class DailySpendingSummary {
  final DateTime date;
  final int day;
  final String isoDateKey;
  final double totalAmount;
  final int transactionCount;
  final HeatmapIntensity intensity;
  final ExpenseList expenses;

  const DailySpendingSummary({
    required this.date,
    required this.day,
    required this.isoDateKey,
    required this.totalAmount,
    required this.transactionCount,
    required this.intensity,
    required this.expenses,
  });

  bool get hasSpending => totalAmount > 0.0;
}

/// Ringkasan total pengeluaran per kategori untuk grafik Top Spending (A-05).
class CategorySpendingSummary {
  final int categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final double totalAmount;
  final int transactionCount;
  final double percentage;
  final double progressRatio;

  const CategorySpendingSummary({
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    required this.totalAmount,
    required this.transactionCount,
    required this.percentage,
    required this.progressRatio,
  });

  int get roundedPercentage => percentage.round();
}

typedef BudgetSummaryList = List<BudgetSummary>;
typedef BudgetAlertList = List<BudgetThresholdAlert>;
typedef CategoryModelList = List<CategoryModel>;
typedef DailySpendingList = List<DailySpendingSummary>;
typedef CategorySpendingList = List<CategorySpendingSummary>;
typedef ExpensesByPeriodLoader = Future<ExpenseList> Function(
  String periodMonthYear,
);
typedef CategoriesLoader = Future<CategoryModelList> Function();

/// ViewModel untuk Modul 3 (Batas Anggaran & Visual Analitik).
/// Mengikuti alur MVVM: View -> BudgetViewModel -> BudgetRepository -> DbHelper.
class BudgetViewModel extends ChangeNotifier {
  final BudgetRepository _repository;
  final CalculateBudgetUsageUseCase _calculateUsageUseCase;
  final ExpensesByPeriodLoader _loadExpenses;
  final CategoriesLoader _loadCategories;

  BudgetViewModel({
    required BudgetRepository repository,
    CalculateBudgetUsageUseCase? calculateUsageUseCase,
    ExpensesByPeriodLoader? loadExpenses,
    CategoriesLoader? loadCategories,
    String? initialPeriodMonthYear,
  })  : _repository = repository,
        _calculateUsageUseCase =
            calculateUsageUseCase ?? const CalculateBudgetUsageUseCase(),
        _loadExpenses = loadExpenses ?? _defaultExpensesLoader(repository),
        _loadCategories = loadCategories ?? _defaultCategoriesLoader,
        _selectedPeriod =
            initialPeriodMonthYear ?? formatPeriodMonthYear(DateTime.now());

  static ExpensesByPeriodLoader _defaultExpensesLoader(
    BudgetRepository repository,
  ) {
    if (repository is BudgetRepositoryImpl) {
      return repository.getExpensesByPeriod;
    }
    return DbHelper.instance.getExpensesByPeriod;
  }

  static Future<CategoryModelList> _defaultCategoriesLoader() async {
    try {
      return await DbHelper.instance.getCategories();
    } catch (_) {
      return const <CategoryModel>[];
    }
  }

  /// Helper pemformat `DateTime` menjadi periode standar `YYYY-MM`.
  static String formatPeriodMonthYear(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    return '$year-$month';
  }

  static String _shiftPeriodMonth(String periodMonthYear, int monthDelta) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return periodMonthYear;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null) return periodMonthYear;

    final DateTime shifted = DateTime(year, month + monthDelta, 1);
    return formatPeriodMonthYear(shifted);
  }

  // ---------------------------------------------------------------------------
  // STATE UTAMA LAYAR (4 STATUS: loading, error, empty, data)
  // ---------------------------------------------------------------------------

  BudgetUiState _state = BudgetUiState.loading;
  BudgetUiState get state => _state;

  /// Status khusus layar Analitik A-05 (bergantung pada ada/tidaknya transaksi
  /// pada periode aktif, meski batas anggaran belum diatur).
  BudgetUiState get analyticsState {
    if (_state == BudgetUiState.loading) return BudgetUiState.loading;
    if (_state == BudgetUiState.error) return BudgetUiState.error;
    return _periodExpenses.isEmpty ? BudgetUiState.empty : BudgetUiState.data;
  }

  String _selectedPeriod;
  String get selectedPeriod => _selectedPeriod;

  MonthlyBudgetOverview? _overview;
  MonthlyBudgetOverview? get overview => _overview;

  BudgetSummaryList _summaries = const <BudgetSummary>[];
  BudgetSummaryList get summaries => BudgetSummaryList.unmodifiable(_summaries);

  BudgetAlertList _activeAlerts = const <BudgetThresholdAlert>[];
  BudgetAlertList get activeAlerts =>
      BudgetAlertList.unmodifiable(_activeAlerts);

  BudgetAlertList _pendingModalAlerts = const <BudgetThresholdAlert>[];
  BudgetAlertList get pendingModalAlerts =>
      BudgetAlertList.unmodifiable(_pendingModalAlerts);

  ExpenseList _periodExpenses = const <ExpenseModel>[];
  ExpenseList get periodExpenses => ExpenseList.unmodifiable(_periodExpenses);

  String _previousPeriodMonthYear = '';
  String get previousPeriodMonthYear => _previousPeriodMonthYear;

  double _previousMonthTotalExpenses = 0.0;
  double get previousMonthTotalExpenses => _previousMonthTotalExpenses;

  DailySpendingList _dailySpendingSummaries = const <DailySpendingSummary>[];
  DailySpendingList get dailySpendingSummaries =>
      DailySpendingList.unmodifiable(_dailySpendingSummaries);

  CategorySpendingList _categorySpendingSummaries =
      const <CategorySpendingSummary>[];
  CategorySpendingList get topSpendingCategories =>
      CategorySpendingList.unmodifiable(_categorySpendingSummaries);

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  // ---------------------------------------------------------------------------
  // AGREGASI RINGKASAN PERIODE AKTIF (UNTUK HEADER A-03 & KARTU METRIK A-05)
  // ---------------------------------------------------------------------------

  double get totalMonthlyLimit => _overview?.totalBudgetLimit ?? 0.0;

  double get totalMonthlySpent => _overview?.totalBudgetedSpent ?? 0.0;

  double get totalAllExpenses => _overview?.totalAllExpenses ?? 0.0;

  int get periodTransactionCount => _periodExpenses.length;

  /// Persentase selisih pengeluaran periode aktif dibanding bulan sebelumnya.
  /// Bernilai `null` jika bulan sebelumnya belum memiliki transaksi (`0`).
  double? get expenseChangePercentage {
    if (_previousMonthTotalExpenses <= 0.0) return null;
    return ((totalAllExpenses - _previousMonthTotalExpenses) /
            _previousMonthTotalExpenses) *
        100.0;
  }

  double get maxDailyExpenseAmount {
    double maxVal = 0.0;
    for (final item in _dailySpendingSummaries) {
      if (item.totalAmount > maxVal) {
        maxVal = item.totalAmount;
      }
    }
    return maxVal;
  }

  int get activeSpendingDaysCount {
    int count = 0;
    for (final item in _dailySpendingSummaries) {
      if (item.hasSpending) count++;
    }
    return count;
  }

  double get totalRemainingBudget {
    final double remaining = _overview?.totalRemainingBudget ?? 0.0;
    return remaining < 0.0 ? 0.0 : remaining;
  }

  /// Persentase pemakaian total pada periode aktif (skala 0.0 - 100.0+).
  double get totalUsagePercentage => _overview?.overallUsagePercentage ?? 0.0;

  /// Rasio 0.0 - 1.0 untuk progress bar utama di Layar A-03.
  double get overallProgressRatio => _overview?.overallProgressRatio ?? 0.0;

  bool get hasWarningOrExceeded => _activeAlerts.isNotEmpty;

  BudgetSummaryList get warning80Summaries =>
      _summaries.where((s) => s.isNearLimit).toList(growable: false);

  BudgetSummaryList get exceededSummaries =>
      _summaries.where((s) => s.isLimitReached).toList(growable: false);

  // ---------------------------------------------------------------------------
  // LOAD, CHANGE PERIOD & RECALCULATE (FR-16, FR-19 & SINKRONISASI TRANSAKSI)
  // ---------------------------------------------------------------------------

  /// Mengubah periode `YYYY-MM` aktif dan langsung memuat ulang data anggaran
  /// serta analitik visual.
  Future<void> changePeriod(String newPeriodMonthYear) async {
    final String normalized = newPeriodMonthYear.trim();
    if (normalized.isEmpty || normalized == _selectedPeriod) return;
    _selectedPeriod = normalized;
    await loadBudgets();
  }

  /// Memuat daftar batas anggaran, pengeluaran periode aktif, dan data analitik
  /// pada [_selectedPeriod].
  Future<void> loadBudgets({bool showLoading = true}) async {
    if (showLoading) {
      _state = BudgetUiState.loading;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      // Coba sinkronisasi data tertunda secara non-blocking saat online.
      try {
        await _repository.syncPendingBudgets();
      } catch (syncError, syncStack) {
        if (kDebugMode) {
          developer.log(
            'Sinkronisasi anggaran tertunda dilewati (offline): $syncError',
            name: 'BudgetViewModel',
            error: syncError,
            stackTrace: syncStack,
          );
        }
      }

      final BudgetLimitList limits =
          await _repository.getBudgetsByPeriod(_selectedPeriod);
      final ExpenseList expenses = await _loadExpenses(_selectedPeriod);
      final CategoryModelList categories = await _loadCategories();

      // Ambil total pengeluaran bulan sebelumnya untuk badge perbandingan A-05.
      final String prevPeriod = _shiftPeriodMonth(_selectedPeriod, -1);
      double prevTotal = 0.0;
      try {
        final ExpenseList prevExpenses = await _loadExpenses(prevPeriod);
        for (final exp in prevExpenses) {
          if (exp.amount > 0.0) {
            prevTotal += exp.amount;
          }
        }
      } catch (prevError, prevStack) {
        if (kDebugMode) {
          developer.log(
            'Gagal memuat pengeluaran bulan sebelumnya ($prevPeriod): $prevError',
            name: 'BudgetViewModel',
            error: prevError,
            stackTrace: prevStack,
          );
        }
      }

      final MonthlyBudgetOverview computedOverview =
          _calculateUsageUseCase.execute(
        budgetLimits: limits,
        expenses: expenses,
        periodMonthYear: _selectedPeriod,
        categories: categories,
      );

      final BudgetAlertList currentAlerts = <BudgetThresholdAlert>[];
      final BudgetAlertList newlyTriggeredAlerts = <BudgetThresholdAlert>[];

      for (final summary in computedOverview.categorySummaries) {
        await _evaluateThresholdAlert(
          summary: summary,
          currentAlerts: currentAlerts,
          newlyTriggeredAlerts: newlyTriggeredAlerts,
        );
      }

      _overview = computedOverview;
      _summaries = computedOverview.categorySummaries;
      _periodExpenses = ExpenseList.unmodifiable(expenses);
      _previousPeriodMonthYear = prevPeriod;
      _previousMonthTotalExpenses = prevTotal;
      _dailySpendingSummaries = _buildDailyHeatmapSummaries(
        _selectedPeriod,
        expenses,
      );
      _categorySpendingSummaries = _buildCategorySpendingBreakdown(
        expenses,
        categories,
        computedOverview.totalAllExpenses,
      );

      _activeAlerts = currentAlerts;
      if (newlyTriggeredAlerts.isNotEmpty) {
        _pendingModalAlerts = newlyTriggeredAlerts;
      }

      if (newlyTriggeredAlerts.isNotEmpty) {
       _pendingModalAlerts = newlyTriggeredAlerts;
          for (final BudgetThresholdAlert alert in newlyTriggeredAlerts) {
            unawaited(
              BudgetNotificationService.instance
                  .showBudgetThresholdNotification(alert),
            );
          }
      }

      _errorMessage = null;
      _state = _summaries.isEmpty ? BudgetUiState.empty : BudgetUiState.data;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memuat ringkasan anggaran & analitik periode $_selectedPeriod: $e',
          name: 'BudgetViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage =
          'Gagal memuat data bulan $_selectedPeriod. Periksa koneksi atau coba lagi.';
      _state = BudgetUiState.error;
    }

    notifyListeners();
  }

  /// Dipanggil setelah transaksi pengeluaran baru disimpan, diubah, atau dihapus
  /// untuk menghitung ulang anggaran & grafik analitik.
  Future<void> recalculateAfterExpenseChange({
    String? affectedPeriodMonthYear,
  }) async {
    if (affectedPeriodMonthYear != null &&
        affectedPeriodMonthYear.trim().isNotEmpty &&
        affectedPeriodMonthYear.trim() != _selectedPeriod) {
      return;
    }
    await loadBudgets(showLoading: false);
  }

  /// Menyusun agregasi harian untuk Kalender Heatmap (FR-19).
  DailySpendingList _buildDailyHeatmapSummaries(
    String periodMonthYear,
    ExpenseList expenses,
  ) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return const <DailySpendingSummary>[];
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return const <DailySpendingSummary>[];
    }

    final int daysInMonth = DateTime(year, month + 1, 0).day;
    final Map<int, List<ExpenseModel>> groupedByDay = <int, List<ExpenseModel>>{};
    final Map<int, double> totalByDay = <int, double>{};

    for (final expense in expenses) {
      final double amount = expense.amount < 0.0 ? 0.0 : expense.amount;
      final DateTime? parsedDate = DateTime.tryParse(expense.expenseDate.trim());
      if (parsedDate == null) continue;
      if (parsedDate.year != year || parsedDate.month != month) continue;

      final int day = parsedDate.day;
      groupedByDay.putIfAbsent(day, () => <ExpenseModel>[]).add(expense);
      totalByDay[day] = (totalByDay[day] ?? 0.0) + amount;
    }

    double maxDaily = 0.0;
    for (final total in totalByDay.values) {
      if (total > maxDaily) {
        maxDaily = total;
      }
    }

    final String yearStr = year.toString().padLeft(4, '0');
    final String monthStr = month.toString().padLeft(2, '0');
    final DailySpendingList result = <DailySpendingSummary>[];

    for (int day = 1; day <= daysInMonth; day++) {
      final double dayTotal = totalByDay[day] ?? 0.0;
      final ExpenseList dayExpenses =
          groupedByDay[day] ?? const <ExpenseModel>[];

      final HeatmapIntensity intensity;
      if (dayTotal <= 0.0 || maxDaily <= 0.0) {
        intensity = HeatmapIntensity.none;
      } else {
        final double ratio = dayTotal / maxDaily;
        if (ratio >= 0.67) {
          intensity = HeatmapIntensity.high;
        } else if (ratio >= 0.34) {
          intensity = HeatmapIntensity.medium;
        } else {
          intensity = HeatmapIntensity.low;
        }
      }

      final String dayStr = day.toString().padLeft(2, '0');
      result.add(
        DailySpendingSummary(
          date: DateTime(year, month, day),
          day: day,
          isoDateKey: '$yearStr-$monthStr-$dayStr',
          totalAmount: dayTotal,
          transactionCount: dayExpenses.length,
          intensity: intensity,
          expenses: ExpenseList.unmodifiable(dayExpenses),
        ),
      );
    }

    return result;
  }

  /// Menyusun daftar Top Spending per kategori yang diurutkan dari terbesar.
  CategorySpendingList _buildCategorySpendingBreakdown(
    ExpenseList expenses,
    CategoryModelList categories,
    double totalAllExpenses,
  ) {
    if (expenses.isEmpty) return const <CategorySpendingSummary>[];

    final Map<int, CategoryModel> categoryLookup = <int, CategoryModel>{
      for (final cat in categories)
        if (cat.id != null) cat.id!: cat,
    };

    final Map<int, _CategoryAccumulator> accumulators =
        <int, _CategoryAccumulator>{};

    for (final expense in expenses) {
      final double amount = expense.amount < 0.0 ? 0.0 : expense.amount;
      final CategoryModel? matched = categoryLookup[expense.categoryId];

      final _CategoryAccumulator acc = accumulators.putIfAbsent(
        expense.categoryId,
        () => _CategoryAccumulator(
          categoryId: expense.categoryId,
          categoryName:
              expense.categoryName ?? matched?.name ?? 'Kategori Lainnya',
          categoryIcon: expense.categoryIcon ?? matched?.iconName,
          categoryColor: expense.categoryColor ?? matched?.colorHex,
        ),
      );

      acc.totalAmount += amount;
      acc.transactionCount += 1;
    }

    final double safeTotal = totalAllExpenses > 0.0 ? totalAllExpenses : 1.0;
    final CategorySpendingList list = accumulators.values.map((acc) {
      final double pct =
          totalAllExpenses > 0.0 ? (acc.totalAmount / safeTotal) * 100.0 : 0.0;
      final double ratio =
          totalAllExpenses > 0.0 ? (acc.totalAmount / safeTotal).clamp(0.0, 1.0) : 0.0;

      return CategorySpendingSummary(
        categoryId: acc.categoryId,
        categoryName: acc.categoryName,
        categoryIcon: acc.categoryIcon,
        categoryColor: acc.categoryColor,
        totalAmount: acc.totalAmount,
        transactionCount: acc.transactionCount,
        percentage: pct,
        progressRatio: ratio,
      );
    }).toList(growable: false);

    list.sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    return list;
  }

  /// Mengevaluasi ambang batas 80% dan 100% sesuai FR-21.
  Future<void> _evaluateThresholdAlert({
    required BudgetSummary summary,
    required BudgetAlertList currentAlerts,
    required BudgetAlertList newlyTriggeredAlerts,
  }) async {
    final BudgetLimit limit = summary.budgetLimit;
    final int budgetId = limit.id ?? 0;
    final String categoryName = limit.categoryName ?? 'Kategori';

    if (summary.shouldTrigger100Alert) {
      final BudgetThresholdAlert alert = BudgetThresholdAlert(
        budgetId: budgetId,
        categoryId: limit.categoryId,
        categoryName: categoryName,
        periodMonthYear: limit.periodMonthYear,
        monthlyLimit: limit.monthlyLimit,
        spentAmount: summary.spentAmount,
        usagePercentage: summary.usagePercentage,
        level: BudgetAlertLevel.exceeded100,
      );
      currentAlerts.add(alert);

      if (summary.shouldTrigger80Alert && budgetId > 0) {
        await _repository.markAlert80Sent(budgetId, sent: true);
        newlyTriggeredAlerts.add(alert);
      }
    } else if (summary.usagePercentage >= 80.0) {
      final BudgetThresholdAlert alert = BudgetThresholdAlert(
        budgetId: budgetId,
        categoryId: limit.categoryId,
        categoryName: categoryName,
        periodMonthYear: limit.periodMonthYear,
        monthlyLimit: limit.monthlyLimit,
        spentAmount: summary.spentAmount,
        usagePercentage: summary.usagePercentage,
        level: BudgetAlertLevel.warning80,
      );
      currentAlerts.add(alert);

      if (summary.shouldTrigger80Alert && budgetId > 0) {
        final bool marked =
            await _repository.markAlert80Sent(budgetId, sent: true);
        if (marked) {
          newlyTriggeredAlerts.add(alert);
          if (kDebugMode) {
            developer.log(
              'Peringatan 80% dipicu untuk $categoryName (${summary.usagePercentage.toStringAsFixed(1)}%).',
              name: 'BudgetViewModel',
            );
          }
        }
      }
    }
  }

  /// Menandai bahwa modal peringatan A-04 / notifikasi lokal sudah ditampilkan.
  void consumePendingModalAlerts() {
    if (_pendingModalAlerts.isEmpty) return;
    _pendingModalAlerts = const <BudgetThresholdAlert>[];
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // CREATE, UPDATE, DELETE BATAS ANGGARAN (FR-15, FR-17, FR-18)
  // ---------------------------------------------------------------------------

  Future<bool> saveBudget({
    required int categoryId,
    required double monthlyLimit,
    String? periodMonthYear,
  }) async {
    if (monthlyLimit <= 0) {
      _errorMessage = 'Nominal batas anggaran harus lebih besar dari Rp0.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final String targetPeriod =
          (periodMonthYear ?? _selectedPeriod).trim();
      final BudgetLimit newBudget = BudgetLimit(
        categoryId: categoryId,
        monthlyLimit: monthlyLimit,
        periodMonthYear: targetPeriod,
        alert80Sent: false,
        isSynced: false,
        updatedAt: DateTime.now().toIso8601String(),
        isDeleted: false,
      );

      final int insertedId = await _repository.saveBudget(newBudget);
      if (insertedId <= 0) {
        _errorMessage = 'Batas anggaran gagal disimpan ke database lokal.';
        _isSubmitting = false;
        notifyListeners();
        return false;
      }

      _selectedPeriod = targetPeriod;
      _isSubmitting = false;
      await loadBudgets(showLoading: false);
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menyimpan batas anggaran: $e',
          name: 'BudgetViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Terjadi kesalahan saat menyimpan batas anggaran.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateBudget({
    required BudgetLimit existingBudget,
    required double newMonthlyLimit,
  }) async {
    if (newMonthlyLimit <= 0) {
      _errorMessage = 'Nominal batas anggaran baru harus lebih dari Rp0.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final ExpenseList periodExpenses =
          await _loadExpenses(existingBudget.periodMonthYear);
      final BudgetSummary recalculated =
          _calculateUsageUseCase.calculateForSingleBudget(
        budgetLimit: existingBudget.copyWith(monthlyLimit: newMonthlyLimit),
        expenses: periodExpenses,
      );
      final bool shouldResetAlert = recalculated.usagePercentage < 80.0;

      final BudgetLimit updatedModel = existingBudget.copyWith(
        monthlyLimit: newMonthlyLimit,
        alert80Sent: shouldResetAlert ? false : existingBudget.alert80Sent,
        isSynced: false,
        updatedAt: DateTime.now().toIso8601String(),
      );

      final bool success = await _repository.updateBudget(updatedModel);
      if (!success) {
        _errorMessage = 'Gagal memperbarui batas anggaran.';
        _isSubmitting = false;
        notifyListeners();
        return false;
      }

      _isSubmitting = false;
      await loadBudgets(showLoading: false);
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui batas anggaran: $e',
          name: 'BudgetViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Terjadi kesalahan saat memperbarui batas anggaran.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBudget(int budgetId) async {
    if (budgetId <= 0) return false;

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final bool deleted = await _repository.deleteBudget(budgetId);
      if (!deleted) {
        _errorMessage = 'Gagal menghapus batas anggaran.';
        _isSubmitting = false;
        notifyListeners();
        return false;
      }

      _isSubmitting = false;
      await loadBudgets(showLoading: false);
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menghapus batas anggaran (id=$budgetId): $e',
          name: 'BudgetViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Terjadi kesalahan saat menghapus batas anggaran.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }
}

class _CategoryAccumulator {
  final int categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  double totalAmount = 0.0;
  int transactionCount = 0;

  _CategoryAccumulator({
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });
}