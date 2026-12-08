import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import '../../models/category_model.dart';
import '../../models/expense_model.dart';
import '../services/api_client.dart';
import '../services/db_helper.dart';

class TransactionRepository {
  final DbHelper _dbHelper;
  final ApiClient _apiClient;

  TransactionRepository({
    DbHelper? dbHelper,
    ApiClient? apiClient,
  })  : _dbHelper = dbHelper ?? DbHelper.instance,
        _apiClient = apiClient ?? ApiClient();

  Future<List<CategoryModel>> getCategories() {
    return _dbHelper.getCategories();
  }

  Future<List<ExpenseModel>> getExpenses() async {
    final rows = await _dbHelper.getExpenses();
    return rows.map((row) => ExpenseModel.fromJson(row)).toList();
  }

  /// Menyimpan pengeluaran ke SQLite lokal dulu (Offline-First),
  /// lalu mencoba menyinkronkannya ke server XAMPP/MySQL.
  Future<bool> saveExpense(ExpenseModel expense) async {
    final nowIso = DateTime.now().toIso8601String();
    final localId = await _dbHelper.insertExpense(
      expense,
      isSynced: false,
      updatedAt: nowIso,
    );

    final synced = await _apiClient.syncExpenseToServer(expense);
    if (synced && localId > 0) {
      await _dbHelper.markExpenseSynced(localId, updatedAt: nowIso);
    } else if (!synced && kDebugMode) {
      developer.log(
        'Pengeluaran tersimpan lokal (id=$localId), belum tersinkron ke server.',
        name: 'TransactionRepository',
      );
    }

    return localId > 0;
  }

  Future<void> deleteExpense(int id) async {
    await _dbHelper.deleteExpense(id);
  }
}