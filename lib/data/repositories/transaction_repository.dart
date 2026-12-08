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

  /// Mencoba menyinkronkan ulang seluruh pengeluaran lokal yang masih `is_synced = 0`.
  /// Mengembalikan jumlah baris yang berhasil tersinkronkan.
  Future<int> syncPendingExpenses() async {
    final pendingRows = await _dbHelper.getUnsyncedExpenses();
    if (pendingRows.isEmpty) return 0;

    var syncedCount = 0;
    for (final row in pendingRows) {
      final rawId = row['id'];
      final localId = rawId is int ? rawId : int.tryParse('$rawId');
      if (localId == null || localId <= 0) continue;

      final expense = ExpenseModel.fromJson(row);
      final synced = await _apiClient.syncExpenseToServer(expense);
      if (synced) {
        await _dbHelper.markExpenseSynced(
          localId,
          updatedAt: DateTime.now().toIso8601String(),
        );
        syncedCount++;
      }
    }

    if (syncedCount > 0 && kDebugMode) {
      developer.log(
        'Berhasil menyinkronkan $syncedCount pengeluaran tertunda.',
        name: 'TransactionRepository',
      );
    }

    return syncedCount;
  }

  Future<void> deleteExpense(int id) async {
    await _dbHelper.deleteExpense(id);
  }
}