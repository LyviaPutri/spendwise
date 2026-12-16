import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:spendwise/config/app_config.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';

class BudgetRepositoryImpl implements BudgetRepository {
  final DbHelper _dbHelper;
  final http.Client Function() _clientFactory;

  BudgetRepositoryImpl({
    DbHelper? dbHelper,
    http.Client Function()? clientFactory,
  })  : _dbHelper = dbHelper ?? DbHelper.instance,
        _clientFactory = clientFactory ?? http.Client.new;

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
  Future<int> saveBudget(BudgetLimit budget) async {
    final String nowIso = DateTime.now().toIso8601String();

    final BudgetLimit? existing = await getBudgetByCategoryAndPeriod(
      categoryId: budget.categoryId,
      periodMonthYear: budget.periodMonthYear,
    );

    if (existing != null && existing.id != null) {
      final double combinedLimit = existing.monthlyLimit + budget.monthlyLimit;
      final BudgetLimit updated = existing.copyWith(
        monthlyLimit: combinedLimit,
        alert80Sent: false,
        isSynced: false,
        updatedAt: nowIso,
        isDeleted: false,
      );
      await _dbHelper.updateBudgetLimit(
        updated,
        isSynced: false,
        updatedAt: nowIso,
      );
      unawaited(syncPendingBudgets());
      return existing.id!;
    }

    final int localId = await _dbHelper.insertBudgetLimit(
      budget,
      isSynced: false,
      updatedAt: nowIso,
    );
    unawaited(syncPendingBudgets());
    return localId;
  }
  @override
  Future<bool> updateBudget(BudgetLimit budget) async {
    final int affected = await _dbHelper.updateBudgetLimit(
      budget,
      isSynced: false,
      updatedAt: DateTime.now().toIso8601String(),
    );
    if (affected > 0) {
      unawaited(syncPendingBudgets());
      return true;
    }
    return false;
  }

  @override
  Future<bool> deleteBudget(int id) async {
    final int affected = await _dbHelper.softDeleteBudgetLimit(id);
    if (affected > 0) {
      await syncPendingBudgets();
      return true;
    }
    return false;
  }

  @override
  Future<bool> markAlert80Sent(int id, {bool sent = true}) async {
    final int affected =
        await _dbHelper.updateBudgetAlert80Sent(id, sent: sent);
    return affected > 0;
  }

  @override
  Future<CategorySpentMap> getMonthlySpentByCategory(String periodMonthYear) {
    return _dbHelper.getMonthlySpentByCategory(periodMonthYear);
  }

  Future<ExpenseList> getExpensesByPeriod(String periodMonthYear) {
    return _dbHelper.getExpensesByPeriod(periodMonthYear);
  }

  @override
  Future<BudgetLimitList> getUnsyncedBudgets() {
    return _dbHelper.getUnsyncedBudgetLimits();
  }

  @override
  Future<void> syncPendingBudgets() async {
    final BudgetLimitList pendingList = await getUnsyncedBudgets();
    if (pendingList.isEmpty) return;

    final Uri endpoint = Uri.parse('${AppConfig.apiBaseUrl}/budgets/sync.php');
    final http.Client client = _clientFactory();

    try {
      for (final BudgetLimit item in pendingList) {
        final int? localId = item.id;
        if (localId == null) continue;

        final String action = item.isDeleted ? 'delete' : 'upsert';
        final Map<String, dynamic> requestBody = <String, dynamic>{
          'action': action,
          'local_id': localId,
          'category_id': item.categoryId,
          'monthly_limit': item.monthlyLimit,
          'period_month_year': item.periodMonthYear,
          'alert_80_sent': item.alert80Sent ? 1 : 0,
          'updated_at': item.updatedAt ?? DateTime.now().toIso8601String(),
        };

        final http.Response response = await client
            .post(
              endpoint,
              headers: const <String, String>{
                'Content-Type': 'application/json; charset=UTF-8',
                'Accept': 'application/json',
              },
              body: json.encode(requestBody),
            )
            .timeout(AppConfig.requestTimeout);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final dynamic decoded = json.decode(response.body);
          final bool isSuccess =
              decoded is Map<String, dynamic> && decoded['success'] == true;

          if (isSuccess) {
            if (item.isDeleted) {
              await _dbHelper.hardDeleteBudgetLimit(localId);
            } else {
              await _dbHelper.markBudgetLimitSynced(localId);
            }
          }
        } else {
          if (kDebugMode) {
            developer.log(
              'Server merespons status ${response.statusCode} untuk budget local_id=$localId',
              name: 'BudgetRepositoryImpl',
            );
          }
        }
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Sinkronisasi anggaran ke server tertunda (offline / timeout): $e',
          name: 'BudgetRepositoryImpl',
          error: e,
          stackTrace: stackTrace,
        );
      }
    } finally {
      client.close();
    }
  }
}
