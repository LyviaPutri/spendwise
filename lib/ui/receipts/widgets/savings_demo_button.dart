import 'package:flutter/material.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/domain/use_cases/check_monthly_savings_use_case.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';

class SavingsDemoButton extends StatelessWidget {
  const SavingsDemoButton({super.key});

  String _currentPeriod() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
  }

  void _toast(BuildContext context, String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _simulate(BuildContext context) async {
    try {
      final period = _currentPeriod();
      final result = await CheckMonthlySavingsUseCase(
        repository: BudgetRepositoryImpl(),
      ).runForPeriod(period);
      if (!context.mounted) return;
      if (result.totalLimit <= 0) {
        _toast(context, 'Belum ada anggaran di bulan ini. Atur anggaran dulu.');
        return;
      }
      _toast(
        context,
        result.hasSavings
            ? 'Hemat ${BudgetFormatters.formatRupiah(result.saved)}. Notifikasi dikirim.'
            : 'Belum hemat, notif tidak muncul. Anggaran ${BudgetFormatters.formatRupiah(result.totalLimit)}, pengeluaran ${BudgetFormatters.formatRupiah(result.totalSpent)}',
      );
    } catch (e) {
      if (!context.mounted) return;
      _toast(context, 'Simulasi gagal: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.savings_outlined),
      tooltip: 'Simulasi notifikasi hemat',
      onPressed: () => _simulate(context),
    );
  }
}