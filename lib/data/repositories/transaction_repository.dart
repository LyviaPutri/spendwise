import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import '../services/api_client.dart';
import '../services/db_helper.dart';

class TransactionRepository {
  final DbHelper _dbHelper;
  final ApiClient _apiClient;
  final Set<int> _syncingIds = <int>{};
  bool _isSyncingPending = false;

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

  Future<bool> saveExpense(ExpenseModel expense) async {
    final id = await saveExpenseWithId(expense);
    return id != null;
  }

  Future<int?> saveExpenseWithId(ExpenseModel expense) async {
    final nowIso = DateTime.now().toIso8601String();
    final localId = await _dbHelper.insertExpense(
      expense,
      isSynced: false,
      updatedAt: nowIso,
    );

    if (localId > 0) {
      final expenseWithId = ExpenseModel(
        id: localId,
        categoryId: expense.categoryId,
        amount: expense.amount,
        expenseDate: expense.expenseDate,
        merchantName: expense.merchantName,
        paymentMethod: expense.paymentMethod,
        notes: expense.notes,
        source: expense.source,
      );
      unawaited(_syncExpenseById(expenseWithId, localId, nowIso));
      return localId;
    }
    return null;
  }

  Future<void> _syncExpenseById(
    ExpenseModel expense,
    int localId,
    String nowIso,
  ) async {
    if (_syncingIds.contains(localId)) return;
    _syncingIds.add(localId);

    try {
      final synced = await _apiClient.syncExpenseToServer(expense);
      if (synced) {
        await _dbHelper.markExpenseSynced(localId, updatedAt: nowIso);
      } else if (kDebugMode) {
        developer.log(
          'Pengeluaran tersimpan lokal (id=$localId), belum tersinkron ke server.',
          name: 'TransactionRepository',
        );
      }
    } finally {
      _syncingIds.remove(localId);
    }
  }

  Future<bool> updateExpense(ExpenseModel expense) async {
    final id = expense.id;
    if (id == null || id <= 0) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui pengeluaran: id tidak valid ($id).',
          name: 'TransactionRepository',
        );
      }
      return false;
    }

    ExpenseModel? previousExpense;
    try {
      final existingRows = await _dbHelper.getExpenses();
      for (final row in existingRows) {
        if (row is Map<String, dynamic>) {
          final parsed = ExpenseModel.fromJson(row);
          if (parsed.id == id) {
            previousExpense = parsed;
            break;
          }
        }
      }
    } catch (_) {}

    final nowIso = DateTime.now().toIso8601String();
    final payload = <String, dynamic>{
      ...expense.toJson(),
      'is_synced': 0,
      'updated_at': nowIso,
    }..remove('id');

    final updatedRows = await _dbHelper.updateExpenseRaw(id, payload);
    if (updatedRows <= 0) {
      return false;
    }

    if (_syncingIds.contains(id)) return true;
    _syncingIds.add(id);
    try {
      final synced = await _apiClient.updateExpenseOnServer(
        expense,
        previousExpense: previousExpense,
      );
      if (synced) {
        await _dbHelper.markExpenseSynced(id, updatedAt: nowIso);
      } else if (kDebugMode) {
        developer.log(
          'Pengeluaran id=$id terupdate lokal, belum tersinkron ke server.',
          name: 'TransactionRepository',
        );
      }
    } finally {
      _syncingIds.remove(id);
    }

    return true;
  }

  Future<int> syncPendingExpenses() async {
    if (_isSyncingPending) return 0;
    _isSyncingPending = true;

    try {
      final pendingRows = await _dbHelper.getUnsyncedExpenses();
      if (pendingRows.isEmpty) return 0;

      var syncedCount = 0;
      for (final row in pendingRows) {
        final rawId = row['id'];
        final localId = rawId is int ? rawId : int.tryParse('$rawId');
        if (localId == null || localId <= 0 || _syncingIds.contains(localId)) {
          continue;
        }

        _syncingIds.add(localId);
        try {
          final expense = ExpenseModel.fromJson(row);
          final synced = await _apiClient.syncExpenseToServer(expense);
          if (synced) {
            await _dbHelper.markExpenseSynced(
              localId,
              updatedAt: DateTime.now().toIso8601String(),
            );
            syncedCount++;
          }
        } finally {
          _syncingIds.remove(localId);
        }
      }

      if (syncedCount > 0 && kDebugMode) {
        developer.log(
          'Berhasil menyinkronkan $syncedCount pengeluaran tertunda.',
          name: 'TransactionRepository',
        );
      }

      return syncedCount;
    } finally {
      _isSyncingPending = false;
    }
  }

  Future<void> deleteExpense(int id) async {
    await _dbHelper.deleteExpense(id);
  }
}