import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/modules/expense/screens/expense_list_screen.dart';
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

  double _calculateMonthlyTotal(List<ExpenseModel> expenses) {
    final now = DateTime.now();
    var total = 0.0;
    for (final exp in expenses) {
      final parsed = DateTime.tryParse(exp.expenseDate);
      if (parsed != null && parsed.year == now.year && parsed.month == now.month) {
        total += exp.amount;
      }
    }
    return total;
  }

  List<ExpenseModel> _getRecentExpenses(List<ExpenseModel> expenses) {
    final sorted = [...expenses]..sort((a, b) {
        final dateA = DateTime.tryParse(a.expenseDate) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = DateTime.tryParse(b.expenseDate) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    return sorted.take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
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
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.black),
            onPressed: () {},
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
                        _viewModel.errorMessage ?? 'Gagal memuat data pengeluaran.',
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
              final totalBulanIni = _calculateMonthlyTotal(_viewModel.expenses);
              final recentExpenses = _getRecentExpenses(_viewModel.expenses);
              return RefreshIndicator(
                onRefresh: _viewModel.loadInitialData,
                color: const Color(0xFF2563EB),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDashboardCard(totalBulanIni),
                      const SizedBox(height: 16),
                      _buildWarningCard(),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Transaksi Terbaru',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                      _buildRecentTransactions(recentExpenses, _viewModel.categories),
                    ],
                  ),
                ),
              );
          }
        },
      ),
    );
  }

  Widget _buildDashboardCard(double totalBulanIni) {
    const double targetBudget = 2000000;
    final double remainingBudget = targetBudget - totalBulanIni;
    final double percentage = totalBulanIni / targetBudget;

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
              const Text('Pengeluaran Bulan Ini', style: TextStyle(color: Colors.grey)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                'Anggaran: ${_formatRupiah(targetBudget)}',
                style: const TextStyle(color: Colors.grey),
              ),
              Text(
                'Sisa ${_formatRupiah(remainingBudget)}',
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage > 1 ? 1 : percentage,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${(percentage * 100).toStringAsFixed(0)}% anggaran terpakai',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: percentage > 0.8 ? Colors.red.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      color: percentage > 0.8 ? Colors.red : Colors.green,
                      size: 8,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      percentage > 0.8 ? 'Kritis' : 'Aman',
                      style: TextStyle(
                        color: percentage > 0.8 ? Colors.red : Colors.green,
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

  Widget _buildWarningCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Catatan Tim',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Fitur limit warning per kategori akan dikerjakan oleh Nasywa.',
                  style: TextStyle(color: Color(0xFF92400E), fontSize: 12),
                ),
              ],
            ),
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
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
            ),
          ),
        );
      },
    );
  }
}