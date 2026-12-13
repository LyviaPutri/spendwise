import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';

import 'testing/fake_budget_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBudgetRepository fakeRepository;
  late BudgetViewModel viewModel;

  const String periodDec = '2026-12';
  const String periodNov = '2026-11';

  setUp(() {
    fakeRepository = FakeBudgetRepository();
    viewModel = BudgetViewModel(
      repository: fakeRepository,
      calculateUsageUseCase: const CalculateBudgetUsageUseCase(),
      loadExpenses: fakeRepository.getExpensesByPeriod,
      loadCategories: fakeRepository.getCategories,
      initialPeriodMonthYear: periodDec,
    );
  });

  group('BudgetViewModel Unit Tests (Modul 3)', () {
    test('transisi state menjadi empty ketika periode belum memiliki anggaran',
        () async {
      expect(viewModel.state, BudgetUiState.loading);

      await viewModel.loadBudgets();

      expect(viewModel.state, BudgetUiState.empty);
      expect(viewModel.summaries, isEmpty);
      expect(viewModel.totalMonthlyLimit, 0.0);
      expect(viewModel.activeAlerts, isEmpty);
      expect(viewModel.errorMessage, isNull);
    });

    test('transisi state menjadi error ketika repository melempar pengecualian',
        () async {
      fakeRepository.shouldThrowError = true;

      await viewModel.loadBudgets();

      expect(viewModel.state, BudgetUiState.error);
      expect(viewModel.errorMessage, isNotNull);
      expect(viewModel.errorMessage, contains(periodDec));
    });

    test(
        'saveBudget menyimpan batas baru, memicu sinkronisasi, dan berstatus Aman (< 80%)',
        () async {
      fakeRepository.setMonthlySpent(periodDec, <int, double>{1: 50000});

      final bool saved = await viewModel.saveBudget(
        categoryId: 1,
        monthlyLimit: 250000,
      );

      expect(saved, isTrue);
      expect(fakeRepository.savedBudgetsLog.length, 1);
      expect(fakeRepository.syncCallCount, greaterThanOrEqualTo(1));
      expect(viewModel.state, BudgetUiState.data);
      expect(viewModel.summaries.length, 1);

      final BudgetSummary summary = viewModel.summaries.first;
      expect(summary.monthlyLimit, 250000);
      expect(summary.spentAmount, 50000);
      expect(summary.usagePercentage, 20.0);
      expect(summary.status, BudgetThresholdStatus.safe);
      expect(viewModel.activeAlerts, isEmpty);
    });

    test('updateBudget dan deleteBudget memperbarui state dan log repository',
        () async {
      await viewModel.saveBudget(categoryId: 1, monthlyLimit: 200000);
      final BudgetLimit created = viewModel.summaries.first.budgetLimit;

      final bool updated = await viewModel.updateBudget(
        existingBudget: created,
        newMonthlyLimit: 500000,
      );
      expect(updated, isTrue);
      expect(fakeRepository.updatedBudgetsLog.length, 1);
      expect(viewModel.summaries.first.monthlyLimit, 500000);

      final bool deleted = await viewModel.deleteBudget(created.id!);
      expect(deleted, isTrue);
      expect(fakeRepository.deletedIdsLog, contains(created.id));
      expect(viewModel.state, BudgetUiState.empty);
      expect(viewModel.summaries, isEmpty);
    });

    test('changePeriod memuat ulang data sesuai bulan yang dipilih', () async {
      fakeRepository.seedBudgets(<BudgetLimit>[
        const BudgetLimit(
          id: 1,
          categoryId: 1,
          categoryName: 'Makanan',
          monthlyLimit: 300000,
          periodMonthYear: periodDec,
        ),
        const BudgetLimit(
          id: 2,
          categoryId: 2,
          categoryName: 'Transport',
          monthlyLimit: 150000,
          periodMonthYear: periodNov,
        ),
      ]);

      await viewModel.loadBudgets();
      expect(viewModel.selectedPeriod, periodDec);
      expect(viewModel.summaries.first.budgetLimit.categoryName, 'Makanan');

      await viewModel.changePeriod(periodNov);
      expect(viewModel.selectedPeriod, periodNov);
      expect(viewModel.summaries.length, 1);
      expect(viewModel.summaries.first.budgetLimit.categoryName, 'Transport');
    });

    test(
        'evaluasi ambang batas >= 80% memicu peringatan Hampir Habis & markAlert80Sent',
        () async {
      fakeRepository.seedBudgets(<BudgetLimit>[
        const BudgetLimit(
          id: 10,
          categoryId: 1,
          categoryName: 'Makanan',
          monthlyLimit: 100000,
          periodMonthYear: periodDec,
          alert80Sent: false,
        ),
      ]);
      fakeRepository.setMonthlySpent(periodDec, <int, double>{1: 85000});

      await viewModel.loadBudgets();

      expect(viewModel.state, BudgetUiState.data);
      expect(viewModel.summaries.first.status, BudgetThresholdStatus.nearLimit);
      expect(viewModel.summaries.first.roundedPercentage, 85);
      expect(viewModel.activeAlerts.length, 1);
      expect(viewModel.activeAlerts.first.level, BudgetAlertLevel.warning80);
      expect(viewModel.activeAlerts.first.isExceeded, isFalse);
      expect(viewModel.pendingModalAlerts.length, 1);
      expect(fakeRepository.markedAlert80Log[10], isTrue);

      viewModel.consumePendingModalAlerts();
      expect(viewModel.pendingModalAlerts, isEmpty);
    });

    test(
        'evaluasi ambang batas >= 100% memicu status Batas Tercapai dan sisa kuota 0',
        () async {
      fakeRepository.seedBudgets(<BudgetLimit>[
        const BudgetLimit(
          id: 20,
          categoryId: 2,
          categoryName: 'Transport',
          monthlyLimit: 100000,
          periodMonthYear: periodDec,
          alert80Sent: true,
        ),
      ]);
      fakeRepository.setMonthlySpent(periodDec, <int, double>{2: 120000});

      await viewModel.loadBudgets();

      expect(
        viewModel.summaries.first.status,
        BudgetThresholdStatus.limitReached,
      );
      expect(viewModel.totalRemainingBudget, 0.0);
      expect(viewModel.activeAlerts.length, 1);
      expect(viewModel.activeAlerts.first.level, BudgetAlertLevel.exceeded100);
      expect(viewModel.activeAlerts.first.isExceeded, isTrue);
    });
  });
}