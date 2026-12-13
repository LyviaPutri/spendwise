import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/data/services/budget_pdf_service.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/ui/budgets/widgets/budget_warning_modal.dart';

/// Pilihan filter periode laporan PDF pada Layar A-06 (FR-20).
enum PdfReportPeriodFilter {
  currentMonth,
  previousMonth,
  allTransactions,
}

class _ReportPreviewSnapshot {
  final String periodTitle;
  final String periodFileSlug;
  final double totalBudgetLimit;
  final double totalBudgetedSpent;
  final double totalAllExpenses;
  final double totalRemainingBudget;
  final double overallUsagePercentage;
  final BudgetSummaryList budgetSummaries;
  final CategorySpendingList categorySpendings;
  final ExpenseList expenses;

  const _ReportPreviewSnapshot({
    required this.periodTitle,
    required this.periodFileSlug,
    required this.totalBudgetLimit,
    required this.totalBudgetedSpent,
    required this.totalAllExpenses,
    required this.totalRemainingBudget,
    required this.overallUsagePercentage,
    required this.budgetSummaries,
    required this.categorySpendings,
    required this.expenses,
  });

  int get transactionCount => expenses.length;
}

/// Layar A-06: Ekspor Laporan Rekapitulasi PDF (FR-20).
class BudgetExportPdfScreen extends StatefulWidget {
  final BudgetPdfService pdfService;
  final VoidCallback? onLihatPengeluaran;

  const BudgetExportPdfScreen({
    super.key,
    this.pdfService = const BudgetPdfService(),
    this.onLihatPengeluaran,
  });

  @override
  State<BudgetExportPdfScreen> createState() => _BudgetExportPdfScreenState();
}

class _BudgetExportPdfScreenState extends State<BudgetExportPdfScreen> {
  PdfReportPeriodFilter _selectedPeriodFilter =
      PdfReportPeriodFilter.currentMonth;
  PdfReportContentType _selectedContentType =
      PdfReportContentType.allTransactions;

  bool _isLoadingPreviewData = false;
  bool _isExporting = false;
  _ReportPreviewSnapshot? _customFilterSnapshot;
  GeneratedBudgetPdfResult? _lastExportResult;

  Future<void> _onPeriodFilterChanged(PdfReportPeriodFilter? value) async {
    if (value == null || value == _selectedPeriodFilter) return;

    setState(() {
      _selectedPeriodFilter = value;
      _customFilterSnapshot = null;
    });

    if (value == PdfReportPeriodFilter.currentMonth) {
      return;
    }

    await _loadSnapshotForNonCurrentFilter(value);
  }

  Future<void> _loadSnapshotForNonCurrentFilter(
    PdfReportPeriodFilter filter,
  ) async {
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();
    final DbHelper db = context.read<DbHelper>();

    setState(() {
      _isLoadingPreviewData = true;
    });

    try {
      final List<CategoryModel> categories = await db.getCategories();
      final Map<int, CategoryModel> categoryMap = <int, CategoryModel>{
        for (final cat in categories)
          if (cat.id != null) cat.id!: cat,
      };

      if (filter == PdfReportPeriodFilter.previousMonth) {
        final String prevPeriod = viewModel.previousPeriodMonthYear;
        final List<BudgetLimit> limits =
            await db.getBudgetLimitsByPeriod(prevPeriod);
        final List<ExpenseModel> expenses =
            await db.getExpensesByPeriod(prevPeriod);

        final MonthlyBudgetOverview overview =
            const CalculateBudgetUsageUseCase().execute(
          budgetLimits: limits,
          expenses: expenses,
          periodMonthYear: prevPeriod,
          categories: categories,
        );

        final CategorySpendingList catSpendings = _aggregateCategorySpendings(
          expenses: expenses,
          categoryMap: categoryMap,
          totalAllExpenses: overview.totalAllExpenses,
        );

        if (!mounted) return;
        setState(() {
          _customFilterSnapshot = _ReportPreviewSnapshot(
            periodTitle: BudgetFormatters.formatPeriodLabel(prevPeriod),
            periodFileSlug: prevPeriod,
            totalBudgetLimit: overview.totalBudgetLimit,
            totalBudgetedSpent: overview.totalBudgetedSpent,
            totalAllExpenses: overview.totalAllExpenses,
            totalRemainingBudget: overview.totalRemainingBudget < 0
                ? 0
                : overview.totalRemainingBudget,
            overallUsagePercentage: overview.overallUsagePercentage,
            budgetSummaries: overview.categorySummaries,
            categorySpendings: catSpendings,
            expenses: expenses,
          );
          _isLoadingPreviewData = false;
        });
      } else {
        // Semua Transaksi lintas seluruh periode yang ada
        final List<dynamic> rawRows = await db.getExpenses();
        final List<ExpenseModel> allExpenses = rawRows
            .map(
              (dynamic row) => ExpenseModel.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(growable: false);

        final Set<String> distinctPeriods = <String>{
          viewModel.selectedPeriod,
          for (final exp in allExpenses)
            if (exp.expenseDate.trim().length >= 7)
              exp.expenseDate.trim().substring(0, 7),
        };

        final List<BudgetSummary> allSummaries = <BudgetSummary>[];
        double sumBudgetLimit = 0.0;
        double sumBudgetedSpent = 0.0;
        double sumAllExpenses = 0.0;

        for (final exp in allExpenses) {
          if (exp.amount > 0) sumAllExpenses += exp.amount;
        }

        for (final period in distinctPeriods) {
          final List<BudgetLimit> limits =
              await db.getBudgetLimitsByPeriod(period);
          if (limits.isEmpty) continue;
          final MonthlyBudgetOverview periodOverview =
              const CalculateBudgetUsageUseCase().execute(
            budgetLimits: limits,
            expenses: allExpenses,
            periodMonthYear: period,
            categories: categories,
          );
          allSummaries.addAll(periodOverview.categorySummaries);
          sumBudgetLimit += periodOverview.totalBudgetLimit;
          sumBudgetedSpent += periodOverview.totalBudgetedSpent;
        }

        final double remaining = sumBudgetLimit - sumBudgetedSpent;
        final double pct = sumBudgetLimit > 0
            ? (sumBudgetedSpent / sumBudgetLimit) * 100.0
            : 0.0;

        final CategorySpendingList catSpendings = _aggregateCategorySpendings(
          expenses: allExpenses,
          categoryMap: categoryMap,
          totalAllExpenses: sumAllExpenses,
        );

        if (!mounted) return;
        setState(() {
          _customFilterSnapshot = _ReportPreviewSnapshot(
            periodTitle: 'Semua Transaksi',
            periodFileSlug: 'Semua_Transaksi',
            totalBudgetLimit: sumBudgetLimit,
            totalBudgetedSpent: sumBudgetedSpent,
            totalAllExpenses: sumAllExpenses,
            totalRemainingBudget: remaining < 0 ? 0 : remaining,
            overallUsagePercentage: pct,
            budgetSummaries: allSummaries,
            categorySpendings: catSpendings,
            expenses: allExpenses,
          );
          _isLoadingPreviewData = false;
        });
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menyiapkan pratinjau laporan PDF: $e',
          name: 'BudgetExportPdfScreen',
          error: e,
          stackTrace: stackTrace,
        );
      }
      if (!mounted) return;
      setState(() {
        _isLoadingPreviewData = false;
      });
    }
  }

  CategorySpendingList _aggregateCategorySpendings({
    required ExpenseList expenses,
    required Map<int, CategoryModel> categoryMap,
    required double totalAllExpenses,
  }) {
    if (expenses.isEmpty) return const <CategorySpendingSummary>[];

    final Map<int, double> sumByCat = <int, double>{};
    final Map<int, int> countByCat = <int, int>{};
    final Map<int, String> nameByCat = <int, String>{};

    for (final exp in expenses) {
      final double amt = exp.amount < 0 ? 0.0 : exp.amount;
      sumByCat[exp.categoryId] = (sumByCat[exp.categoryId] ?? 0.0) + amt;
      countByCat[exp.categoryId] = (countByCat[exp.categoryId] ?? 0) + 1;
      nameByCat[exp.categoryId] = exp.categoryName ??
          categoryMap[exp.categoryId]?.name ??
          'Kategori Lainnya';
    }

    final double safeTotal = totalAllExpenses > 0 ? totalAllExpenses : 1.0;
    final List<CategorySpendingSummary> list = sumByCat.keys.map((int catId) {
      final double total = sumByCat[catId] ?? 0.0;
      final CategoryModel? cat = categoryMap[catId];
      return CategorySpendingSummary(
        categoryId: catId,
        categoryName: nameByCat[catId] ?? 'Kategori Lainnya',
        categoryIcon: cat?.iconName,
        categoryColor: cat?.colorHex,
        totalAmount: total,
        transactionCount: countByCat[catId] ?? 0,
        percentage:
            totalAllExpenses > 0 ? (total / safeTotal) * 100.0 : 0.0,
        progressRatio: totalAllExpenses > 0
            ? (total / safeTotal).clamp(0.0, 1.0)
            : 0.0,
      );
    }).toList(growable: false);

    list.sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    return list;
  }

  _ReportPreviewSnapshot _resolveActiveSnapshot(BudgetViewModel viewModel) {
    if (_selectedPeriodFilter != PdfReportPeriodFilter.currentMonth &&
        _customFilterSnapshot != null) {
      return _customFilterSnapshot!;
    }

    final String activePeriod = viewModel.selectedPeriod;
    return _ReportPreviewSnapshot(
      periodTitle: BudgetFormatters.formatPeriodLabel(activePeriod),
      periodFileSlug: activePeriod,
      totalBudgetLimit: viewModel.totalMonthlyLimit,
      totalBudgetedSpent: viewModel.totalMonthlySpent,
      totalAllExpenses: viewModel.totalAllExpenses,
      totalRemainingBudget: viewModel.totalRemainingBudget,
      overallUsagePercentage: viewModel.totalUsagePercentage,
      budgetSummaries: viewModel.summaries,
      categorySpendings: viewModel.topSpendingCategories,
      expenses: viewModel.periodExpenses,
    );
  }

  Future<void> _handleExportPdf() async {
    if (_isExporting || _isLoadingPreviewData) return;

    final BudgetViewModel viewModel = context.read<BudgetViewModel>();
    final _ReportPreviewSnapshot snapshot = _resolveActiveSnapshot(viewModel);

    setState(() {
      _isExporting = true;
    });

    try {
      final GeneratedBudgetPdfResult result =
          await widget.pdfService.exportAndSavePdf(
        periodTitle: snapshot.periodTitle,
        periodFileSlug: snapshot.periodFileSlug,
        contentType: _selectedContentType,
        totalBudgetLimit: snapshot.totalBudgetLimit,
        totalBudgetedSpent: snapshot.totalBudgetedSpent,
        totalAllExpenses: snapshot.totalAllExpenses,
        totalRemainingBudget: snapshot.totalRemainingBudget,
        overallUsagePercentage: snapshot.overallUsagePercentage,
        budgetSummaries: snapshot.budgetSummaries,
        categorySpendings: snapshot.categorySpendings,
        expenses: snapshot.expenses,
      );

      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _lastExportResult = result;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          backgroundColor: BudgetDesignTokens.successGreen,
          content: Text('PDF tersimpan: ${result.fileName}'),
          action: SnackBarAction(
            label: 'Buka / Bagikan',
            textColor: Colors.white,
            onPressed: () {
              widget.pdfService.shareOrPreviewPdf(result);
            },
          ),
        ),
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal mengekspor laporan PDF: $e',
          name: 'BudgetExportPdfScreen',
          error: e,
          stackTrace: stackTrace,
        );
      }
      if (!mounted) return;
      setState(() {
        _isExporting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: BudgetDesignTokens.dangerRed,
          content: Text('Gagal membuat file PDF. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();

    return ListenableBuilder(
      listenable: viewModel,
      builder: (BuildContext context, Widget? child) {
        final String currentMonthLabel =
            BudgetFormatters.formatPeriodLabel(viewModel.selectedPeriod);
        final String previousMonthLabel = BudgetFormatters.formatPeriodLabel(
          viewModel.previousPeriodMonthYear,
        );
        final _ReportPreviewSnapshot snapshot =
            _resolveActiveSnapshot(viewModel);

        return Scaffold(
          backgroundColor: BudgetDesignTokens.pageBackground,
          appBar: AppBar(
            backgroundColor: BudgetDesignTokens.cardBackground,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'Ekspor Laporan',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
            actions: [
              _ExportNotificationBell(
                alertCount: viewModel.activeAlerts.length,
                onPressed: () {
                  if (viewModel.activeAlerts.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Semua anggaran periode ini masih dalam batas aman (< 80%).',
                        ),
                      ),
                    );
                    return;
                  }
                  BudgetWarningModal.show(
                    context,
                    alerts: viewModel.activeAlerts,
                    onLihatPengeluaran: widget.onLihatPengeluaran,
                  );
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                // 1. Card Filter Periode Laporan (rounded-xl)
                _FilterSectionCard(
                  title: 'Periode Laporan',
                  child: Column(
                    children: [
                      _StyledRadioTile<PdfReportPeriodFilter>(
                        title: currentMonthLabel,
                        value: PdfReportPeriodFilter.currentMonth,
                        groupValue: _selectedPeriodFilter,
                        onChanged: _onPeriodFilterChanged,
                      ),
                      const Divider(
                        height: 1,
                        color: BudgetDesignTokens.borderGrey,
                      ),
                      _StyledRadioTile<PdfReportPeriodFilter>(
                        title: previousMonthLabel,
                        value: PdfReportPeriodFilter.previousMonth,
                        groupValue: _selectedPeriodFilter,
                        onChanged: _onPeriodFilterChanged,
                      ),
                      const Divider(
                        height: 1,
                        color: BudgetDesignTokens.borderGrey,
                      ),
                      _StyledRadioTile<PdfReportPeriodFilter>(
                        title: 'Semua Transaksi',
                        value: PdfReportPeriodFilter.allTransactions,
                        groupValue: _selectedPeriodFilter,
                        onChanged: _onPeriodFilterChanged,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Card Filter Isi Laporan (rounded-xl)
                _FilterSectionCard(
                  title: 'Isi Laporan',
                  child: Column(
                    children: PdfReportContentType.values.map((type) {
                      final bool isLast =
                          type == PdfReportContentType.values.last;
                      return Column(
                        children: [
                          _StyledRadioTile<PdfReportContentType>(
                            title: type.title,
                            subtitle: type.subtitle,
                            value: type,
                            groupValue: _selectedContentType,
                            onChanged: (PdfReportContentType? val) {
                              if (val == null) return;
                              setState(() {
                                _selectedContentType = val;
                              });
                            },
                          ),
                          if (!isLast)
                            const Divider(
                              height: 1,
                              color: BudgetDesignTokens.borderGrey,
                            ),
                        ],
                      );
                    }).toList(growable: false),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Card Pratinjau Laporan (rounded-xl)
                _ReportPreviewCard(
                  snapshot: snapshot,
                  contentType: _selectedContentType,
                  isLoading: _isLoadingPreviewData,
                ),
                const SizedBox(height: 16),

                // 4. Privacy Footer
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: BudgetDesignTokens.mutedSlate,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'PDF disimpan langsung di penyimpanan lokal perangkat.',
                        style: TextStyle(
                          fontSize: 12,
                          color: BudgetDesignTokens.mutedSlate,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 5. Tombol Utama Halaman: Primary Blue ↗ Ekspor PDF
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BudgetDesignTokens.brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BudgetDesignTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: (_isExporting || _isLoadingPreviewData)
                        ? null
                        : _handleExportPdf,
                    icon: _isExporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.north_east_rounded, size: 20),
                    label: Text(
                      _isExporting ? 'Menyusun PDF...' : 'Ekspor PDF',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                // Kartu Informasi File Terakhir yang Berhasil Diekspor
                if (_lastExportResult != null) ...[
                  const SizedBox(height: 12),
                  _ExportedFileSuccessBanner(
                    result: _lastExportResult!,
                    onSharePressed: () =>
                        widget.pdfService.shareOrPreviewPdf(_lastExportResult!),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ExportNotificationBell extends StatelessWidget {
  final int alertCount;
  final VoidCallback onPressed;

  const _ExportNotificationBell({
    required this.alertCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Peringatan Anggaran',
          icon: const Icon(
            Icons.notifications_outlined,
            color: Color(0xFF0F172A),
          ),
          onPressed: onPressed,
        ),
        if (alertCount > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: BudgetDesignTokens.dangerRed,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                alertCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterSectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _FilterSectionCard({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _StyledRadioTile<T> extends StatelessWidget {
  final String title;
  final String? subtitle;
  final T value;
  final T groupValue;
  final ValueChanged<T?> onChanged;

  const _StyledRadioTile({
    required this.title,
    this.subtitle,
    required this.value,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSelected = value == groupValue;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? BudgetDesignTokens.brandBlue
                      : BudgetDesignTokens.mutedLight,
                  width: isSelected ? 6.0 : 1.6,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportPreviewCard extends StatelessWidget {
  final _ReportPreviewSnapshot snapshot;
  final PdfReportContentType contentType;
  final bool isLoading;

  const _ReportPreviewCard({
    required this.snapshot,
    required this.contentType,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pratinjau Laporan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor:
                    BudgetDesignTokens.brandBlue.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.description_outlined,
                  color: BudgetDesignTokens.brandBlue,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Laporan Pengeluaran',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${snapshot.periodTitle} • ${contentType.title}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: BudgetDesignTokens.borderGrey),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: BudgetDesignTokens.brandBlue,
                  ),
                ),
              ),
            )
          else ...[
            _PreviewMetricRow(
              label: 'Total Anggaran',
              value: BudgetFormatters.formatRupiah(snapshot.totalBudgetLimit),
            ),
            const SizedBox(height: 8),
            _PreviewMetricRow(
              label: 'Total Pengeluaran',
              value: BudgetFormatters.formatRupiah(snapshot.totalAllExpenses),
            ),
            const SizedBox(height: 8),
            _PreviewMetricRow(
              label: 'Sisa Anggaran',
              value:
                  BudgetFormatters.formatRupiah(snapshot.totalRemainingBudget),
            ),
            const SizedBox(height: 8),
            _PreviewMetricRow(
              label: 'Cakupan Data',
              value:
                  '${snapshot.categorySpendings.length} kategori (${snapshot.transactionCount} transaksi)',
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewMetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewMetricRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: BudgetDesignTokens.mutedSlate,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

class _ExportedFileSuccessBanner extends StatelessWidget {
  final GeneratedBudgetPdfResult result;
  final VoidCallback onSharePressed;

  const _ExportedFileSuccessBanner({
    required this.result,
    required this.onSharePressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.successGreenSoft,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(
          color: BudgetDesignTokens.successGreen.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            color: BudgetDesignTokens.successGreen,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  result.filePath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: BudgetDesignTokens.mutedSlate,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSharePressed,
            child: const Text(
              'Buka',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BudgetDesignTokens.brandBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}