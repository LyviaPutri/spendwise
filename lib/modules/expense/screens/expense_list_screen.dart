import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/data/repositories/receipt_repository.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import '../../../presentation/viewmodels/transaction_viewmodel.dart';
import 'add_expense_screen.dart';

class ExpenseListScreen extends StatefulWidget {
  final TransactionViewModel? viewModel;

  const ExpenseListScreen({
    super.key,
    this.viewModel,
  });

  @override
  State<ExpenseListScreen> createState() => _ExpenseListScreenState();
}

class _ExpenseListScreenState extends State<ExpenseListScreen> {
  late final TransactionViewModel _viewModel;
  late final bool _ownsViewModel;
  final ReceiptRepository _receiptRepo = ReceiptRepository();
  Map<int?, int> _receiptCounts = {};

  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String _selectedFilter = 'Semua';
  final List<String> _filters = [
    'Semua',
    'Makanan',
    'Transport',
    'Belanja',
    'Hiburan',
    'Lainnya',
  ];

  String _selectedTimeFilter = 'Semua';
  final List<String> _timeFilters = [
    'Semua',
    'Hari ini',
    'Minggu ini',
    'Bulan ini',
  ];

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? TransactionViewModel();
    _viewModel.loadInitialData();
    _viewModel.addListener(_loadReceiptCounts);
    _loadReceiptCounts();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_loadReceiptCounts);
    _searchController.dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _loadReceiptCounts() async {
    try {
      final all = await _receiptRepo.getAll();
      final counts = <int?, int>{};
      for (final r in all) {
        counts[r.expenseId] = (counts[r.expenseId] ?? 0) + 1;
      }
      if (!mounted) return;
      setState(() => _receiptCounts = counts);
    } catch (_) {}
  }

  void _showCenterDeleteOverlay(BuildContext context, String message) {
    final overlay = Overlay.of(context, rootOverlay: true);

    final entry = OverlayEntry(
      builder: (overlayContext) => Positioned.fill(
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xE60F172A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  message,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 2), () {
      if (entry.mounted) {
        entry.remove();
      }
    });
  }

  Future<void> _deleteExpense(int? id) async {
    if (id == null) return;
    await _viewModel.removeExpense(id);

    if (mounted) {
      final msg = _viewModel.errorMessage ?? 'Transaksi berhasil dihapus';
      _showCenterDeleteOverlay(context, msg);
    }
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

  Map<String, List<ExpenseModel>> _groupExpensesByDate(
    List<ExpenseModel> sourceExpenses,
    List<CategoryModel> categories,
  ) {
    final Map<String, List<ExpenseModel>> grouped = {};
    final DateTime now = DateTime.now();

    for (final expense in sourceExpenses) {
      final category = _findCategory(expense.categoryId, categories);
      final categoryName = category?.name ?? 'Lainnya';

      if (_searchQuery.isNotEmpty) {
        final merchant = expense.merchantName.toLowerCase();
        final notes = (expense.notes ?? '').toLowerCase();
        final catLower = categoryName.toLowerCase();
        final query = _searchQuery.toLowerCase();

        if (!merchant.contains(query) &&
            !notes.contains(query) &&
            !catLower.contains(query)) {
          continue;
        }
      }

      final bool matchCategory =
          _selectedFilter == 'Semua' || categoryName == _selectedFilter;
      if (!matchCategory) continue;

      final DateTime? expenseDate = DateTime.tryParse(expense.expenseDate);
      if (expenseDate == null) continue;

      bool matchTime = false;
      if (_selectedTimeFilter == 'Semua') {
        matchTime = true;
      } else if (_selectedTimeFilter == 'Hari ini') {
        matchTime = expenseDate.year == now.year &&
            expenseDate.month == now.month &&
            expenseDate.day == now.day;
      } else if (_selectedTimeFilter == 'Minggu ini') {
        final int daysToSubtract = now.weekday - 1;
        final DateTime startOfWeek = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: daysToSubtract));
        final DateTime endOfWeek = startOfWeek.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );

        matchTime = expenseDate
                .isAfter(startOfWeek.subtract(const Duration(seconds: 1))) &&
            expenseDate.isBefore(endOfWeek.add(const Duration(seconds: 1)));
      } else if (_selectedTimeFilter == 'Bulan ini') {
        matchTime =
            expenseDate.year == now.year && expenseDate.month == now.month;
      }

      if (!matchTime) continue;

      final String dateString = DateFormat('dd MMMM yyyy').format(expenseDate);
      grouped.putIfAbsent(dateString, () => []);
      grouped[dateString]!.add(expense);
    }

    return grouped;
  }

  String _formatRupiah(double amount, {String symbol = 'Rp'}) {
    String formatted = NumberFormat.currency(
      locale: 'id',
      symbol: symbol,
      decimalDigits: 2,
    ).format(amount);
    if (formatted.endsWith(',00')) {
      formatted = formatted.substring(0, formatted.length - 3);
    }
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Cari catatan atau toko...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 16),
                ),
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontFamily: 'Inter',
                  fontSize: 16,
                ),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
              )
            : const Text(
                'Riwayat Pengeluaran',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
        actions: [
          IconButton(
            icon: Icon(
              _isSearching ? Icons.close_rounded : Icons.search,
              color: const Color(0xFF0F172A),
            ),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _isSearching = false;
                  _searchQuery = '';
                  _searchController.clear();
                } else {
                  _isSearching = true;
                }
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _timeFilters.map((filter) {
                final isSelected = filter == _selectedTimeFilter;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedTimeFilter = filter);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      filter,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: _filters.map((filter) {
                final isSelected = filter == _selectedFilter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(
                      filter,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF64748B),
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: const Color(0xFF2563EB),
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFE2E8F0),
                    ),
                    onSelected: (bool selected) {
                      setState(() {
                        _selectedFilter = filter;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(color: Color(0xFFF1F5F9), thickness: 1),
          Expanded(
            child: ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) {
                if (_viewModel.state == TransactionUiState.loading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (_viewModel.state == TransactionUiState.error) {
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
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: Color(0xFFEF4444),
                            ),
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
                }

                final groupedExpenses = _groupExpensesByDate(
                  _viewModel.expenses,
                  _viewModel.categories,
                );

                return RefreshIndicator(
                  onRefresh: () async {
                    await _viewModel.loadInitialData();
                    await _loadReceiptCounts();
                  },
                  color: const Color(0xFF2563EB),
                  child: groupedExpenses.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.5,
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.receipt_long_rounded,
                                      size: 48,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _searchQuery.isNotEmpty
                                          ? 'Tidak ada transaksi dengan kata kunci "$_searchQuery"'
                                          : 'Belum ada transaksi di periode/kategori ini',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        color: Color(0xFF64748B),
                                        fontSize: 13,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          itemCount: groupedExpenses.length,
                          itemBuilder: (context, index) {
                            final String dateKey =
                                groupedExpenses.keys.elementAt(index);
                            final List<ExpenseModel> dayExpenses =
                                groupedExpenses[dateKey]!;

                            final double totalDay = dayExpenses.fold(
                              0.0,
                              (sum, item) => sum + item.amount,
                            );
                            final String totalDayStr =
                                _formatRupiah(totalDay, symbol: 'Rp');

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12.0,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        dateKey,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                      Text(
                                        totalDayStr,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ...dayExpenses.map((expense) {
                                  final category = _findCategory(
                                    expense.categoryId,
                                    _viewModel.categories,
                                  );
                                  final amountStr = _formatRupiah(
                                    expense.amount,
                                    symbol: '-Rp',
                                  );
                                  final parsedDate =
                                      DateTime.tryParse(expense.expenseDate);
                                  final timeStr = parsedDate != null
                                      ? DateFormat('HH:mm').format(parsedDate)
                                      : '--:--';
                                  final catColor =
                                      _getColor(category?.colorHex);
                                  final catIcon =
                                      _getIconData(category?.iconName);
                                  final categoryLabel =
                                      category?.name ?? 'Lainnya';
                                  final notesTrimmed =
                                      expense.notes?.trim() ?? '';
                                  final displayTitle = notesTrimmed.isEmpty
                                      ? (expense.merchantName.trim().isNotEmpty
                                          ? expense.merchantName.trim()
                                          : 'Pengeluaran')
                                      : notesTrimmed;
                                  final paymentLabel =
                                      (expense.paymentMethod?.trim().isNotEmpty ??
                                              false)
                                          ? expense.paymentMethod!.trim()
                                          : 'Tunai';
                                  final expenseId = expense.id;
                                  final receiptCount =
                                      _receiptCounts[expenseId] ?? 0;

                                  return Dismissible(
                                    key: Key(
                                      expenseId?.toString() ??
                                          '${expense.expenseDate}_${expense.amount}',
                                    ),
                                    direction: DismissDirection.endToStart,
                                    confirmDismiss: (direction) async {
                                      return await showDialog<bool>(
                                        context: context,
                                        builder: (BuildContext context) {
                                          return AlertDialog(
                                            title: const Text(
                                              'Hapus Transaksi?',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            content: const Text(
                                              'Tindakan ini tidak dapat dibatalkan.',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            actions: <Widget>[
                                              TextButton(
                                                onPressed: () => Navigator.of(
                                                  context,
                                                ).pop(false),
                                                child: const Text(
                                                  'Batal',
                                                  style: TextStyle(
                                                    color: Color(0xFF64748B),
                                                    fontFamily: 'Inter',
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: () => Navigator.of(
                                                  context,
                                                ).pop(true),
                                                child: const Text(
                                                  'Hapus',
                                                  style: TextStyle(
                                                    color: Color(0xFFEF4444),
                                                    fontFamily: 'Inter',
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 20.0),
                                      margin: const EdgeInsets.only(
                                        bottom: 16.0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    onDismissed: (direction) {
                                      _deleteExpense(expenseId);
                                    },
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                AddExpenseScreen(
                                              expenseId: expenseId,
                                              initialAmount: expense.amount,
                                              initialCategoryId:
                                                  expense.categoryId,
                                              initialNotes: expense.notes,
                                              initialPaymentMethod:
                                                  expense.paymentMethod,
                                              initialDate: parsedDate ??
                                                  DateTime.now(),
                                            ),
                                          ),
                                        );
                                        await _viewModel.loadInitialData();
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 16.0,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: catColor.withValues(
                                                  alpha: 0.1,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                catIcon,
                                                color: catColor,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          displayTitle,
                                                          style:
                                                              const TextStyle(
                                                            fontFamily: 'Inter',
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontSize: 14,
                                                            color: Color(
                                                              0xFF0F172A,
                                                            ),
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: const Color(
                                                            0xFFF1F5F9,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                        ),
                                                        child: Text(
                                                          paymentLabel,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 9,
                                                            color: Color(
                                                              0xFF64748B,
                                                            ),
                                                            fontFamily: 'Inter',
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Row(
                                                    children: [
                                                      Text(
                                                        categoryLabel,
                                                        style: TextStyle(
                                                          fontFamily: 'Inter',
                                                          fontSize: 12,
                                                          color: catColor,
                                                          fontWeight: FontWeight.w500,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        timeStr,
                                                        style: const TextStyle(
                                                          fontFamily: 'Inter',
                                                          fontSize: 12,
                                                          color: Color(0xFF94A3B8),
                                                        ),
                                                      ),
                                                      if (receiptCount > 0) ...[
                                                        const SizedBox(width: 8),
                                                        const Icon(
                                                          Icons.attach_file,
                                                          size: 13,
                                                          color: Color(0xFF2563EB),
                                                        ),
                                                        Text(
                                                          '$receiptCount',
                                                          style: const TextStyle(
                                                            fontFamily: 'Inter',
                                                            fontSize: 12,
                                                            color: Color(0xFF2563EB),
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              amountStr,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const Divider(color: Color(0xFFF1F5F9)),
                              ],
                            );
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}