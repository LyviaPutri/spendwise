import 'package:flutter/material.dart';
import 'package:spendwise/app.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/data/services/monthly_savings_notification_service.dart';
import 'package:spendwise/domain/use_cases/calculate_monthly_savings_use_case.dart';
import 'package:spendwise/domain/use_cases/check_monthly_savings_use_case.dart';
import 'package:spendwise/ui/receipts/widgets/savings_celebration_dialog.dart';

Future<void> showSavingsFromPayload(Map<String, dynamic> data) async {
  final rawPeriod = data['itemId']?.toString() ?? '';
  final period = RegExp(r'^\d{4}-\d{2}$').hasMatch(rawPeriod)
      ? rawPeriod
      : CheckMonthlySavingsUseCase.previousPeriod(DateTime.now());

  MonthlySavings? result;
  try {
    final repository = BudgetRepositoryImpl();
    final budgets = await repository.getBudgetsByPeriod(period);
    final spent = await repository.getMonthlySpentByCategory(period);
    result = const CalculateMonthlySavingsUseCase().execute(
      period: period,
      budgets: budgets,
      spentByCategory: spent,
    );
  } catch (_) {
    result = null;
  }

  _present(period, result);
}

void _present(String period, MonthlySavings? result) {
  final context = navigatorKey.currentContext;
  if (context == null) return;

  final label = MonthlySavingsNotificationService.namaBulan(period);

  if (result == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gagal menghitung hemat.')),
    );
    return;
  }

  if (!result.hasSavings) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Belum ada hemat di $label.')),
    );
    return;
  }

  showSavingsCelebration(context, saved: result.saved, periodLabel: label);
}