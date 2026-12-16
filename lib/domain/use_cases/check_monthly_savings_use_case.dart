import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/services/monthly_savings_notification_service.dart';
import 'package:spendwise/domain/use_cases/calculate_monthly_savings_use_case.dart';

class CheckMonthlySavingsUseCase {
  final BudgetRepository repository;
  final CalculateMonthlySavingsUseCase calculator;

  CheckMonthlySavingsUseCase({
    required this.repository,
    this.calculator = const CalculateMonthlySavingsUseCase(),
  });

  static const String _prefsKey = 'last_savings_checked_period';

  static String previousPeriod(DateTime now) {
    final d = DateTime(now.year, now.month - 1);
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
  }

  Future<MonthlySavings> runForPeriod(String period) async {
    final budgets = await repository.getBudgetsByPeriod(period);
    final spent = await repository.getMonthlySpentByCategory(period);
    final result = calculator.execute(
      period: period,
      budgets: budgets,
      spentByCategory: spent,
    );
    if (result.hasSavings) {
      final sent =
          await MonthlySavingsNotificationService.instance.showSavings(result);
      if (!sent) {
        throw StateError('Notifikasi hemat gagal terkirim');
      }
    }
    return result;
  }

  Future<void> checkOnAppOpen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final period = previousPeriod(DateTime.now());
      if (prefs.getString(_prefsKey) == period) return;
      await runForPeriod(period);
      await prefs.setString(_prefsKey, period);
    } catch (e, st) {
      if (kDebugMode) {
        developer.log(
          'Cek hemat bulanan gagal: $e',
          name: 'CheckMonthlySavings',
          error: e,
          stackTrace: st,
        );
      }
    }
  }
}