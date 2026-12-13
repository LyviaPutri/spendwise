import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_screen.dart';

import 'testing/fake_budget_repository.dart';

void main() {
  const String testPeriod = '2026-12';

  BudgetViewModel buildViewModel(FakeBudgetRepository fakeRepo) {
    return BudgetViewModel(
      repository: fakeRepo,
      calculateUsageUseCase: const CalculateBudgetUsageUseCase(),
      loadExpenses: fakeRepo.getExpensesByPeriod,
      loadCategories: fakeRepo.getCategories,
      initialPeriodMonthYear: testPeriod,
    );
  }

  Widget createTestableBudgetApp({
    required FakeBudgetRepository fakeRepository,
    required BudgetViewModel viewModel,
  }) {
    return MultiProvider(
      providers: [
        Provider<BudgetRepository>.value(value: fakeRepository),
        ChangeNotifierProvider<BudgetViewModel>.value(value: viewModel),
      ],
      child: const MaterialApp(
        home: BudgetScreen(),
      ),
    );
  }

  group('BudgetScreen (A-03) Widget Tests', () {
    testWidgets(
      'merender empty state dan membuka form Tambah Batas Anggaran saat tombol diketuk',
      (WidgetTester tester) async {
        final FakeBudgetRepository fakeRepo = FakeBudgetRepository();
        final BudgetViewModel viewModel = buildViewModel(fakeRepo);
        await viewModel.loadBudgets();

        await tester.pumpWidget(
          createTestableBudgetApp(
            fakeRepository: fakeRepo,
            viewModel: viewModel,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Anggaran'), findsOneWidget);
        expect(find.text('Desember 2026'), findsOneWidget);
        expect(find.text('Belum Ada Batas Anggaran'), findsOneWidget);

        await tester.tap(find.text('Tambah Anggaran'));
        await tester.pumpAndSettle();

        expect(find.text('Tambah Batas Anggaran'), findsOneWidget);
        expect(find.text('Simpan Batas Anggaran'), findsOneWidget);
      },
    );

    testWidgets(
      'merender kartu kategori dan modal peringatan otomatis saat pemakaian >= 80%',
      (WidgetTester tester) async {
        final FakeBudgetRepository fakeRepo = FakeBudgetRepository()
          ..seedBudgets(<BudgetLimit>[
            const BudgetLimit(
              id: 1,
              categoryId: 1,
              categoryName: 'Makanan',
              categoryIcon: 'restaurant',
              categoryColor: '#F59E0B',
              monthlyLimit: 100000,
              periodMonthYear: testPeriod,
            ),
          ])
          ..setMonthlySpent(testPeriod, <int, double>{1: 85000});

        final BudgetViewModel viewModel = buildViewModel(fakeRepo);
        await viewModel.loadBudgets();

        await tester.pumpWidget(
          createTestableBudgetApp(
            fakeRepository: fakeRepo,
            viewModel: viewModel,
          ),
        );
        await tester.pumpAndSettle();

        // Modal peringatan otomatis (A-04) muncul karena pemakaian 85%
        expect(find.text('Peringatan Anggaran'), findsOneWidget);
        expect(find.text('Kelola Anggaran'), findsOneWidget);

        // Tutup modal peringatan untuk memverifikasi daftar anggaran di layar utama
        await tester.tap(find.text('Kelola Anggaran'));
        await tester.pumpAndSettle();

        expect(find.text('Rincian Anggaran per Kategori'), findsOneWidget);
        expect(find.text('Makanan'), findsOneWidget);
        expect(find.text('Hampir habis'), findsOneWidget);
        expect(find.text('85% terpakai'), findsOneWidget);
      },
    );

    testWidgets(
      'merender error state dan tombol Coba Lagi ketika gagal memuat data',
      (WidgetTester tester) async {
        final FakeBudgetRepository fakeRepo = FakeBudgetRepository()
          ..shouldThrowError = true;

        final BudgetViewModel viewModel = buildViewModel(fakeRepo);
        await viewModel.loadBudgets();

        await tester.pumpWidget(
          createTestableBudgetApp(
            fakeRepository: fakeRepo,
            viewModel: viewModel,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);
      },
    );
  });
}