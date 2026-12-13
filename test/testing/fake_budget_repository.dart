import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';

/// Implementasi palsu (Fake) dari [BudgetRepository] untuk kebutuhan
/// Unit Test & Widget Test Modul 3 tanpa ketergantungan SQLite/HTTP.
class FakeBudgetRepository implements BudgetRepository {
  final List<BudgetLimit> _budgets = <BudgetLimit>[];
  final Map<String, CategorySpentMap> _spentByPeriod =
      <String, CategorySpentMap>{};
  final Map<String, ExpenseList> _expensesByPeriod = <String, ExpenseList>{};
  final List<CategoryModel> _categories = <CategoryModel>[
    CategoryModel(
      id: 1,
      name: 'Makanan',
      iconName: 'restaurant',
      colorHex: '#F59E0B',
    ),
    CategoryModel(
      id: 2,
      name: 'Transport',
      iconName: 'directions_car',
      colorHex: '#2196F3',
    ),
    CategoryModel(
      id: 3,
      name: 'Belanja',
      iconName: 'shopping_bag',
      colorHex: '#4CAF50',
    ),
  ];

  int _nextId = 1;
  bool shouldThrowError = false;

  /// Pencatat panggilan operasi untuk verifikasi perilaku repository di test.
  final List<BudgetLimit> savedBudgetsLog = <BudgetLimit>[];
  final List<BudgetLimit> updatedBudgetsLog = <BudgetLimit>[];
  final List<int> deletedIdsLog = <int>[];
  final Map<int, bool> markedAlert80Log = <int, bool>{};
  int syncCallCount = 0;

  void seedBudgets(Iterable<BudgetLimit> initialBudgets) {
    _budgets.clear();
    for (final BudgetLimit item in initialBudgets) {
      final int assignedId = item.id ?? _nextId++;
      if (assignedId >= _nextId) {
        _nextId = assignedId + 1;
      }
      _budgets.add(item.copyWith(id: assignedId));
    }
  }

  /// Mengatur daftar pengeluaran periode sekaligus menyinkronkan peta total per kategori.
  void setExpensesForPeriod(String periodMonthYear, ExpenseList expenses) {
    _expensesByPeriod[periodMonthYear] = ExpenseList.from(expenses);
    final Map<int, double> totals = <int, double>{};
    for (final ExpenseModel exp in expenses) {
      totals[exp.categoryId] = (totals[exp.categoryId] ?? 0.0) + exp.amount;
    }
    _spentByPeriod[periodMonthYear] = totals;
  }

  void setMonthlySpent(String periodMonthYear, CategorySpentMap spentMap) {
    _spentByPeriod[periodMonthYear] = Map<int, double>.from(spentMap);
    final List<ExpenseModel> generated = <ExpenseModel>[];
    spentMap.forEach((int categoryId, double amount) {
      if (amount > 0) {
        generated.add(
          ExpenseModel(
            id: generated.length + 1,
            categoryId: categoryId,
            amount: amount,
            expenseDate: '$periodMonthYear-10',
            merchantName: 'Transaksi Uji',
            source: 'manual',
          ),
        );
      }
    });
    _expensesByPeriod[periodMonthYear] = generated;
  }

  void _checkSimulatedError() {
    if (shouldThrowError) {
      throw Exception('Simulasi kegagalan penyimpanan lokal.');
    }
  }

  Future<List<CategoryModel>> getCategories() async {
    return List<CategoryModel>.unmodifiable(_categories);
  }

  @override
  Future<BudgetLimitList> getBudgetsByPeriod(String periodMonthYear) async {
    _checkSimulatedError();
    return _budgets
        .where(
          (BudgetLimit b) =>
              b.periodMonthYear == periodMonthYear && !b.isDeleted,
        )
        .toList(growable: false);
  }

  @override
  Future<BudgetLimit?> getBudgetById(int id) async {
    _checkSimulatedError();
    for (final BudgetLimit b in _budgets) {
      if (b.id == id && !b.isDeleted) return b;
    }
    return null;
  }

  @override
  Future<BudgetLimit?> getBudgetByCategoryAndPeriod({
    required int categoryId,
    required String periodMonthYear,
  }) async {
    _checkSimulatedError();
    for (final BudgetLimit b in _budgets) {
      if (b.categoryId == categoryId &&
          b.periodMonthYear == periodMonthYear &&
          !b.isDeleted) {
        return b;
      }
    }
    return null;
  }

  @override
  Future<int> saveBudget(BudgetLimit budget) async {
    _checkSimulatedError();
    savedBudgetsLog.add(budget);

    final int existingIndex = _budgets.indexWhere(
      (BudgetLimit b) =>
          b.categoryId == budget.categoryId &&
          b.periodMonthYear == budget.periodMonthYear &&
          !b.isDeleted,
    );

    if (existingIndex != -1) {
      final int existingId = _budgets[existingIndex].id!;
      _budgets[existingIndex] = budget.copyWith(
        id: existingId,
        alert80Sent: false,
        isSynced: false,
        isDeleted: false,
      );
      await syncPendingBudgets();
      return existingId;
    }

    final int newId = _nextId++;
    _budgets.add(
      budget.copyWith(
        id: newId,
        isSynced: false,
        isDeleted: false,
      ),
    );
    await syncPendingBudgets();
    return newId;
  }

  @override
  Future<bool> updateBudget(BudgetLimit budget) async {
    _checkSimulatedError();
    updatedBudgetsLog.add(budget);

    final int? targetId = budget.id;
    if (targetId == null) return false;

    final int index = _budgets.indexWhere(
      (BudgetLimit b) => b.id == targetId && !b.isDeleted,
    );
    if (index == -1) return false;

    _budgets[index] = budget.copyWith(isSynced: false);
    await syncPendingBudgets();
    return true;
  }

  @override
  Future<bool> deleteBudget(int id) async {
    _checkSimulatedError();
    deletedIdsLog.add(id);

    final int index = _budgets.indexWhere(
      (BudgetLimit b) => b.id == id && !b.isDeleted,
    );
    if (index == -1) return false;

    _budgets[index] = _budgets[index].copyWith(
      isDeleted: true,
      isSynced: false,
    );
    await syncPendingBudgets();
    return true;
  }

  @override
  Future<bool> markAlert80Sent(int id, {bool sent = true}) async {
    _checkSimulatedError();
    markedAlert80Log[id] = sent;

    final int index = _budgets.indexWhere((BudgetLimit b) => b.id == id);
    if (index == -1) return false;

    _budgets[index] = _budgets[index].copyWith(alert80Sent: sent);
    return true;
  }

  @override
  Future<CategorySpentMap> getMonthlySpentByCategory(
    String periodMonthYear,
  ) async {
    _checkSimulatedError();
    return Map<int, double>.from(
      _spentByPeriod[periodMonthYear] ?? const <int, double>{},
    );
  }

  Future<ExpenseList> getExpensesByPeriod(String periodMonthYear) async {
    _checkSimulatedError();
    return ExpenseList.from(
      _expensesByPeriod[periodMonthYear] ?? const <ExpenseModel>[],
    );
  }

  @override
  Future<BudgetLimitList> getUnsyncedBudgets() async {
    return _budgets
        .where((BudgetLimit b) => !b.isSynced)
        .toList(growable: false);
  }

  @override
  Future<void> syncPendingBudgets() async {
    syncCallCount++;
    for (int i = 0; i < _budgets.length; i++) {
      if (!_budgets[i].isSynced) {
        _budgets[i] = _budgets[i].copyWith(isSynced: true);
      }
    }
  }
}