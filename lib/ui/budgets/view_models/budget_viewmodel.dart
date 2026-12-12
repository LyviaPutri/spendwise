import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';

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

typedef BudgetSummaryList = List<BudgetSummary>;
typedef BudgetAlertList = List<BudgetThresholdAlert>;
typedef CategoryModelList = List<CategoryModel>;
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

  // ---------------------------------------------------------------------------
  // STATE UTAMA LAYAR (4 STATUS: loading, error, empty, data)
  // ---------------------------------------------------------------------------

  BudgetUiState _state = BudgetUiState.loading;
  BudgetUiState get state => _state;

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

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  // ---------------------------------------------------------------------------
  // AGREGASI RINGKASAN PERIODE AKTIF (UNTUK HEADER A-03 & KARTU METRIK)
  // ---------------------------------------------------------------------------

  double get totalMonthlyLimit => _overview?.totalBudgetLimit ?? 0.0;

  double get totalMonthlySpent => _overview?.totalBudgetedSpent ?? 0.0;

  double get totalAllExpenses => _overview?.totalAllExpenses ?? 0.0;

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
  // LOAD, CHANGE PERIOD & RECALCULATE (FR-16 & SINKRONISASI TRANSAKSI)
  // ---------------------------------------------------------------------------

  /// Mengubah periode `YYYY-MM` aktif dan langsung memuat ulang data anggaran.
  Future<void> changePeriod(String newPeriodMonthYear) async {
    final String normalized = newPeriodMonthYear.trim();
    if (normalized.isEmpty || normalized == _selectedPeriod) return;
    _selectedPeriod = normalized;
    await loadBudgets();
  }

  /// Memuat daftar batas anggaran dan menghitung pemakaian pada [_selectedPeriod].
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
      _activeAlerts = currentAlerts;
      if (newlyTriggeredAlerts.isNotEmpty) {
        _pendingModalAlerts = newlyTriggeredAlerts;
      }

      _errorMessage = null;
      _state = _summaries.isEmpty ? BudgetUiState.empty : BudgetUiState.data;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memuat ringkasan anggaran periode $_selectedPeriod: $e',
          name: 'BudgetViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage =
          'Gagal memuat data anggaran bulan $_selectedPeriod. Periksa koneksi atau coba lagi.';
      _state = BudgetUiState.error;
    }

    notifyListeners();
  }

  /// Dipanggil setelah transaksi pengeluaran baru disimpan, diubah, atau dihapus
  /// (baik lewat form manual, OCR, maupun GoPay) untuk menghitung ulang anggaran.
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

  /// Mengevaluasi ambang batas 80% dan 100% sesuai FR-21:
  /// - < 80% : aman
  /// - >= 80% & < 100% : tandai `alert_80_sent = 1` jika belum pernah dikirim
  /// - >= 100% : batas tercapai / overspending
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

  /// Menandai bahwa modal peringatan A-04 / notifikasi lokal sudah ditampilkan
  /// ke pengguna sehingga tidak muncul berulang pada rebuild UI berikutnya.
  void consumePendingModalAlerts() {
    if (_pendingModalAlerts.isEmpty) return;
    _pendingModalAlerts = const <BudgetThresholdAlert>[];
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // CREATE, UPDATE, DELETE BATAS ANGGARAN (FR-15, FR-17, FR-18)
  // ---------------------------------------------------------------------------

  /// Menyimpan batas anggaran kategori baru (FR-15) lalu menyegarkan daftar.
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

  /// Memperbarui nominal batas anggaran yang sudah ada (FR-17).
  /// Jika batas baru dinaikkan sehingga pemakaian turun di bawah 80%,
  /// flag `alert80Sent` di-reset agar peringatan dapat aktif kembali bila naik lagi.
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

  /// Menghapus batas anggaran dengan pola soft-delete (`is_deleted = 1`) (FR-18).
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