import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/modules/expense/screens/expense_list_screen.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_analytics_screen.dart';
import 'package:spendwise/ui/budgets/widgets/budget_warning_modal.dart';
import '../../../presentation/viewmodels/transaction_viewmodel.dart';

class BerandaScreen extends StatefulWidget {
  final TransactionViewModel? viewModel;
  final VoidCallback? onLihatSemuaRiwayat;

  const BerandaScreen({
    super.key,
    this.viewModel,
    this.onLihatSemuaRiwayat,
  });

  @override
  State<BerandaScreen> createState() => _BerandaScreenState();
}

class _BerandaScreenState extends State<BerandaScreen> {
  late final TransactionViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? TransactionViewModel();
    _viewModel.loadInitialData();
  }

  @override
  void dispose() {
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  BudgetViewModel? _tryWatchBudgetViewModel(BuildContext context) {
    try {
      return context.watch<BudgetViewModel>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _openExpenseList() async {
    if (widget.onLihatSemuaRiwayat != null) {
      widget.onLihatSemuaRiwayat!();
      return;
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ExpenseListScreen(),
      ),
    );
    if (!mounted) return;
    await _viewModel.loadInitialData();
  }

  Future<void> _openAnalyticsScreen() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BudgetAnalyticsScreen(
          onLihatPengeluaran: widget.onLihatSemuaRiwayat,
        ),
      ),
    );
  }

  String _formatRupiah(double amount, {String symbol = 'Rp'}) {
    return NumberFormat.currency(
      locale: 'id',
      symbol: symbol,
      decimalDigits: 0,
    ).format(amount);
  }

  IconData _getIconData(String? iconName) {
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant;
      case 'directions_car':
        return Icons.directions_car;
      case 'shopping_bag':
        return Icons.shopping_bag;
      case 'confirmation_number':
        return Icons.confirmation_number;
      default:
        return Icons.grid_view_rounded;
    }
  }

  Color _getColor(String? hexColor) {
    if (hexColor == null || hexColor.isEmpty) {
      return const Color(0xFF64748B);
    }
    var cleaned = hexColor.replaceAll('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    final parsed = int.tryParse(cleaned, radix: 16);
    return parsed != null ? Color(parsed) : const Color(0xFF64748B);
  }

  CategoryModel? _findCategory(int? categoryId, List<CategoryModel> categories) {
    if (categoryId == null) return null;
    for (final cat in categories) {
      if (cat.id == categoryId) {
        return cat;
      }
    }
    return null;
  }

  List<ExpenseModel> _getCurrentMonthExpenses(List<ExpenseModel> expenses) {
    final now = DateTime.now();
    return expenses.where((exp) {
      final parsed = DateTime.tryParse(exp.expenseDate);
      return parsed != null &&
          parsed.year == now.year &&
          parsed.month == now.month;
    }).toList();
  }

  double _calculateMonthlyTotal(List<ExpenseModel> expenses) {
    var total = 0.0;
    for (final exp in _getCurrentMonthExpenses(expenses)) {
      total += exp.amount;
    }
    return total;
  }

  List<ExpenseModel> _getRecentExpenses(List<ExpenseModel> expenses) {
    final sorted = [...expenses]..sort((a, b) {
        final dateA = DateTime.tryParse(a.expenseDate) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = DateTime.tryParse(b.expenseDate) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    return sorted.take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final budgetVm = _tryWatchBudgetViewModel(context);
    final alertCount = budgetVm?.activeAlerts.length ?? 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAFC),
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SpendWise', style: TextStyle(fontSize: 14, color: Colors.grey)),
            Text(
              'Halo, Febiola!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.notifications_outlined,
                  color: Colors.black,
                ),
                onPressed: () {
                  if (budgetVm == null || budgetVm.activeAlerts.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Semua anggaran bulan ini dalam batas aman.',
                        ),
                      ),
                    );
                    return;
                  }
                  BudgetWarningModal.show(
                    context,
                    alerts: budgetVm.activeAlerts,
                    onLihatPengeluaran: widget.onLihatSemuaRiwayat,
                  );
                },
              ),
              if (alertCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      alertCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          switch (_viewModel.state) {
            case TransactionUiState.loading:
              return const Center(child: CircularProgressIndicator());

            case TransactionUiState.error:
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _viewModel.errorMessage ??
                            'Gagal memuat data pengeluaran.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _viewModel.loadInitialData,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              );

            case TransactionUiState.empty:
            case TransactionUiState.data:
              final monthlyExpenses =
                  _getCurrentMonthExpenses(_viewModel.expenses);
              final totalBulanIni = _calculateMonthlyTotal(_viewModel.expenses);
              final recentExpenses = _getRecentExpenses(_viewModel.expenses);
              final double totalBudgetAllCategories =
                  budgetVm?.totalMonthlyLimit ?? 0.0;

              return RefreshIndicator(
                onRefresh: () async {
                  await _viewModel.loadInitialData();
                  await budgetVm?.loadBudgets(showLoading: false);
                },
                color: const Color(0xFF2563EB),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDashboardCard(
                        totalBulanIni,
                        totalBudgetAllCategories,
                      ),
                      const SizedBox(height: 16),
                      _buildAnalyticsPreviewCard(
                        monthlyExpenses,
                        _viewModel.categories,
                        totalBulanIni,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Transaksi Terbaru',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: _openExpenseList,
                            child: const Text(
                              'Lihat semua >',
                              style: TextStyle(color: Color(0xFF2563EB)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildRecentTransactions(
                        recentExpenses,
                        _viewModel.categories,
                      ),
                    ],
                  ),
                ),
              );
          }
        },
      ),
    );
  }

  Widget _buildDashboardCard(double totalBulanIni, double targetBudget) {
    final bool hasBudget = targetBudget > 0;
    final double remainingBudget =
        hasBudget ? (targetBudget - totalBulanIni) : 0.0;
    final double percentage =
        hasBudget ? (totalBulanIni / targetBudget) : 0.0;
    final double clampedProgress = percentage.clamp(0.0, 1.0);

    final Color statusColor;
    final Color statusBgColor;
    final String statusText;

    if (!hasBudget) {
      statusColor = const Color(0xFF64748B);
      statusBgColor = const Color(0xFFF1F5F9);
      statusText = 'Belum diatur';
    } else if (percentage >= 1.0) {
      statusColor = const Color(0xFFEF4444);
      statusBgColor = Colors.red.shade50;
      statusText = 'Melebihi batas';
    } else if (percentage >= 0.8) {
      statusColor = const Color(0xFFF59E0B);
      statusBgColor = Colors.orange.shade50;
      statusText = 'Kritis';
    } else {
      statusColor = const Color(0xFF10B981);
      statusBgColor = Colors.green.shade50;
      statusText = 'Aman';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pengeluaran Bulan Ini',
                style: TextStyle(color: Colors.grey),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  DateFormat('MMM yyyy').format(DateTime.now()),
                  style: const TextStyle(
                    color: Color(0xFF2563EB),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _formatRupiah(totalBulanIni),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                hasBudget
                    ? 'Total Anggaran: ${_formatRupiah(targetBudget)}'
                    : 'Total Anggaran: Rp0',
                style: const TextStyle(color: Colors.grey),
              ),
              Text(
                hasBudget
                    ? (remainingBudget >= 0
                        ? 'Sisa ${_formatRupiah(remainingBudget)}'
                        : 'Lebih ${_formatRupiah(remainingBudget.abs())}')
                    : 'Atur di tab Anggaran',
                style: TextStyle(
                  color: hasBudget
                      ? (remainingBudget >= 0
                          ? const Color(0xFF10B981)
                          : const Color(0xFFEF4444))
                      : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: clampedProgress,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(
                percentage >= 1.0
                    ? const Color(0xFFEF4444)
                    : percentage >= 0.8
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF2563EB),
              ),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                hasBudget
                    ? '${(percentage * 100).toStringAsFixed(0)}% dari total anggaran terpakai'
                    : 'Belum ada batas anggaran bulan ini',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      color: statusColor,
                      size: 8,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsPreviewCard(
    List<ExpenseModel> monthlyExpenses,
    List<CategoryModel> categories,
    double totalBulanIni,
  ) {
    final Map<int, double> spentByCategory = <int, double>{};
    for (final exp in monthlyExpenses) {
      spentByCategory[exp.categoryId] =
          (spentByCategory[exp.categoryId] ?? 0.0) + exp.amount;
    }

    final List<MapEntry<int, double>> sortedEntries =
        spentByCategory.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.donut_large_rounded,
                    size: 20,
                    color: Color(0xFF2563EB),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Analitik Pengeluaran',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: _openAnalyticsScreen,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Lihat selengkapnya >',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (sortedEntries.isEmpty || totalBulanIni <= 0)
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.pie_chart_outline_rounded,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Belum ada pengeluaran bulan ini. Ketuk "Lihat selengkapnya >" untuk membuka visual analitik & laporan PDF.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 30,
                          startDegreeOffset: -90,
                          sections: sortedEntries.map((entry) {
                            final cat = _findCategory(entry.key, categories);
                            final color = _getColor(cat?.colorHex);
                            return PieChartSectionData(
                              color: color,
                              value: entry.value,
                              radius: 18,
                              showTitle: false,
                            );
                          }).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${sortedEntries.length}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const Text(
                            'Kategori',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedEntries.take(3).map((entry) {
                      final cat = _findCategory(entry.key, categories);
                      final color = _getColor(cat?.colorHex);
                      final pct = (entry.value / totalBulanIni) * 100;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cat?.name ?? 'Lainnya',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRecentTransactions(
    List<ExpenseModel> recentExpenses,
    List<CategoryModel> categories,
  ) {
    if (recentExpenses.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: Text('Belum ada transaksi.'),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: recentExpenses.length,
      itemBuilder: (context, index) {
        final expense = recentExpenses[index];
        final category = _findCategory(expense.categoryId, categories);
        final catColor = _getColor(category?.colorHex);
        final catIcon = _getIconData(category?.iconName);
        final parsedDate = DateTime.tryParse(expense.expenseDate);
        final timeStr = parsedDate != null
            ? DateFormat('HH:mm').format(parsedDate)
            : '--:--';
        final notesText = expense.notes?.trim() ?? '';
        final merchantText = expense.merchantName.trim();
        final titleText = notesText.isEmpty
            ? (merchantText.isNotEmpty ? merchantText : 'Pengeluaran')
            : notesText;
        final categoryLabel = category?.name ?? 'Lainnya';

        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(catIcon, color: catColor, size: 20),
            ),
            title: Text(
              titleText,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              '$categoryLabel • $timeStr',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            trailing: Text(
              '-${_formatRupiah(expense.amount)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
          ),
        );
      },
    );
  }
}