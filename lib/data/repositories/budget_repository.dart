import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';

/// Kontrak abstrak Repository untuk Modul 3 (Batas Anggaran & Visual Analitik).
/// Memisahkan lapisan ViewModel dari detail SQLite lokal maupun REST API.
abstract class BudgetRepository {
  Future<BudgetLimitList> getBudgetsByPeriod(String periodMonthYear);

  Future<BudgetLimit?> getBudgetById(int id);

  Future<BudgetLimit?> getBudgetByCategoryAndPeriod({
    required int categoryId,
    required String periodMonthYear,
  });

  Future<int> saveBudget(BudgetLimit budget);

  Future<bool> updateBudget(BudgetLimit budget);

  Future<bool> deleteBudget(int id);

  Future<bool> markAlert80Sent(int id, {bool sent = true});

  Future<CategorySpentMap> getMonthlySpentByCategory(String periodMonthYear);

  Future<BudgetLimitList> getUnsyncedBudgets();

  Future<void> syncPendingBudgets();
}