import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';

typedef BudgetRemoteSyncCallback = Future<bool> Function(BudgetLimit budget);

class BudgetRepositoryImpl implements BudgetRepository {
  final DbHelper _dbHelper;
  final BudgetRemoteSyncCallback? _onSyncUpsertToServer;
  final BudgetRemoteSyncCallback? _onSyncDeleteToServer;

  BudgetRepositoryImpl({
    DbHelper? dbHelper,
    BudgetRemoteSyncCallback? onSyncUpsertToServer,
    BudgetRemoteSyncCallback? onSyncDeleteToServer,
  })  : _dbHelper = dbHelper ?? DbHelper.instance,
        _onSyncUpsertToServer = onSyncUpsertToServer,
        _onSyncDeleteToServer = onSyncDeleteToServer;

  @override
  Future<BudgetLimitList> getBudgetsByPeriod(String periodMonthYear) {
    return _dbHelper.getBudgetLimitsByPeriod(periodMonthYear);
  }

  @override
  Future<BudgetLimit?> getBudgetById(int id) {
    return _dbHelper.getBudgetLimitById(id);
  }

  @override
  Future<BudgetLimit?> getBudgetByCategoryAndPeriod({
    required int categoryId,
    required String periodMonthYear,
  }) {
    return _dbHelper.getBudgetLimitByCategoryAndPeriod(
      categoryId: categoryId,
      periodMonthYear: periodMonthYear,
    );
  }

  @override
  Future<int> saveBudget(BudgetLimit budgetLimit) async {
    final String nowIso = DateTime.now().toIso8601String();
    final int localId = await _dbHelper.insertBudgetLimit(
      budgetLimit,
      isSynced: false,
      updatedAt: nowIso,
    );

    if (localId > 0 && _onSyncUpsertToServer != null) {
      final BudgetLimit savedModel = budgetLimit.copyWith(
        id: localId,
        isSynced: false,
        updatedAt: nowIso,
        isDeleted: false,
      );
      final bool synced = await _trySyncUpsert(savedModel);
      if (synced) {
        await _dbHelper.markBudgetLimitSynced(localId, updatedAt: nowIso);
      }
    } else if (localId > 0 && kDebugMode) {
      developer.log(
        'Batas anggaran tersimpan lokal (id=$localId), menunggu sinkronisasi server.',
        name: 'BudgetRepositoryImpl',
      );
    }

    return localId;
  }

  @override
  Future<bool> updateBudget(BudgetLimit budgetLimit) async {
    final int? id = budgetLimit.id;
    if (id == null || id <= 0) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui batas anggaran: id tidak valid ($id).',
          name: 'BudgetRepositoryImpl',
        );
      }
      return false;
    }

    final String nowIso = DateTime.now().toIso8601String();
    final int updatedRows = await _dbHelper.updateBudgetLimit(
      budgetLimit,
      isSynced: false,
      updatedAt: nowIso,
    );
    if (updatedRows <= 0) return false;

    if (_onSyncUpsertToServer != null) {
      final BudgetLimit updatedModel = budgetLimit.copyWith(
        isSynced: false,
        updatedAt: nowIso,
      );
      final bool synced = await _trySyncUpsert(updatedModel);
      if (synced) {
        await _dbHelper.markBudgetLimitSynced(id, updatedAt: nowIso);
      }
    }

    return true;
  }

  @override
  Future<bool> deleteBudget(int id) async {
    if (id <= 0) return false;

    final BudgetLimit? existing = await _dbHelper.getBudgetLimitById(id);
    if (existing == null) return false;

    final String nowIso = DateTime.now().toIso8601String();
    final int affected = await _dbHelper.softDeleteBudgetLimit(
      id,
      updatedAt: nowIso,
    );
    if (affected <= 0) return false;

    if (_onSyncDeleteToServer != null) {
      final BudgetLimit deletedModel = existing.copyWith(
        isDeleted: true,
        isSynced: false,
        updatedAt: nowIso,
      );
      final bool synced = await _trySyncDelete(deletedModel);
      if (synced) {
        await _dbHelper.hardDeleteBudgetLimit(id);
      } else if (kDebugMode) {
        developer.log(
          'Batas anggaran id=$id ditandai is_deleted=1, menunggu sinkronisasi hapus server.',
          name: 'BudgetRepositoryImpl',
        );
      }
    }

    return true;
  }

  @override
  Future<bool> markAlert80Sent(int id, {bool sent = true}) async {
    if (id <= 0) return false;
    final String nowIso = DateTime.now().toIso8601String();
    final int affected = await _dbHelper.updateBudgetAlert80Sent(
      id,
      sent: sent,
      updatedAt: nowIso,
    );
    return affected > 0;
  }

  @override
  Future<int> syncPendingBudgets() async {
    final BudgetLimitList pendingList =
        await _dbHelper.getUnsyncedBudgetLimits();
    if (pendingList.isEmpty) return 0;

    int syncedCount = 0;
    for (final budget in pendingList) {
      final int? id = budget.id;
      if (id == null || id <= 0) continue;

      if (budget.isDeleted) {
        if (_onSyncDeleteToServer == null) continue;
        final bool deletedOnServer = await _trySyncDelete(budget);
        if (deletedOnServer) {
          await _dbHelper.hardDeleteBudgetLimit(id);
          syncedCount++;
        }
      } else {
        if (_onSyncUpsertToServer == null) continue;
        final bool upsertedOnServer = await _trySyncUpsert(budget);
        if (upsertedOnServer) {
          await _dbHelper.markBudgetLimitSynced(
            id,
            updatedAt: DateTime.now().toIso8601String(),
          );
          syncedCount++;
        }
      }
    }

    if (syncedCount > 0 && kDebugMode) {
      developer.log(
        'Berhasil menyinkronkan $syncedCount perubahan batas anggaran tertunda.',
        name: 'BudgetRepositoryImpl',
      );
    }

    return syncedCount;
  }

  Future<CategorySpentMap> getMonthlySpentByCategory(String periodMonthYear) {
    return _dbHelper.getMonthlySpentByCategory(periodMonthYear);
  }

  Future<ExpenseList> getExpensesByPeriod(String periodMonthYear) {
    return _dbHelper.getExpensesByPeriod(periodMonthYear);
  }

  Future<bool> _trySyncUpsert(BudgetLimit budget) async {
    final callback = _onSyncUpsertToServer;
    if (callback == null) return false;
    try {
      return await callback(budget);
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal sinkronisasi upsert budget_limits (id=${budget.id}): $e',
          name: 'BudgetRepositoryImpl',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    }
  }

  Future<bool> _trySyncDelete(BudgetLimit budget) async {
    final callback = _onSyncDeleteToServer;
    if (callback == null) return false;
    try {
      return await callback(budget);
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal sinkronisasi delete budget_limits (id=${budget.id}): $e',
          name: 'BudgetRepositoryImpl',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    }
  }
}