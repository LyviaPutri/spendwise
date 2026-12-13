import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/ui/budgets/widgets/budget_warning_modal.dart';
import 'package:spendwise/ui/budgets/widgets/budget_export_pdf_screen.dart';

/// Layar A-05: Visual Analytics & Grafik Top Spending (FR-19).
/// Menampilkan:
/// 1. Top Info Bar (Total Pengeluaran, badge % vs bulan lalu, jumlah transaksi)
/// 2. Kalender Heatmap Harian (intensitas Abu-abu, Biru, Oranye, Merah + tap detail)
/// 3. Doughnut Pie Chart Top Spending (`fl_chart`)
/// 4. Category Breakdown ListView
class BudgetAnalyticsScreen extends StatefulWidget {
  final VoidCallback? onLihatPengeluaran;
  final VoidCallback? onOpenExportPdf;

  const BudgetAnalyticsScreen({
    super.key,
    this.onLihatPengeluaran,
    this.onOpenExportPdf,
  });

  @override
  State<BudgetAnalyticsScreen> createState() => _BudgetAnalyticsScreenState();
}

class _BudgetAnalyticsScreenState extends State<BudgetAnalyticsScreen> {
  int? _selectedHeatmapDay;
  String? _lastObservedPeriod;
  int _touchedPieIndex = -1;

  List<String> _buildRecentPeriodOptions(String activePeriod) {
    final DateTime now = DateTime.now();
    final Set<String> options = <String>{activePeriod};
    for (int i = 0; i < 12; i++) {
      final DateTime d = DateTime(now.year, now.month - i, 1);
      options.add(BudgetViewModel.formatPeriodMonthYear(d));
    }
    final List<String> sorted = options.toList(growable: false);
    sorted.sort((a, b) => b.compareTo(a));
    return sorted;
  }

  void _handlePeriodChanged(BudgetViewModel viewModel, String? newPeriod) {
    if (newPeriod == null || newPeriod == viewModel.selectedPeriod) return;
    setState(() {
      _selectedHeatmapDay = null;
      _touchedPieIndex = -1;
    });
    viewModel.changePeriod(newPeriod);
  }

  @override
  Widget build(BuildContext context) {
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();

    return ListenableBuilder(
      listenable: viewModel,
      builder: (BuildContext context, Widget? child) {
        final String currentPeriod = viewModel.selectedPeriod;
        final int? activeDay =
            _lastObservedPeriod == currentPeriod ? _selectedHeatmapDay : null;

        return Scaffold(
          backgroundColor: BudgetDesignTokens.pageBackground,
          appBar: AppBar(
            backgroundColor: BudgetDesignTokens.cardBackground,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'Analitik',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
            actions: [
              if (widget.onOpenExportPdf != null)
                IconButton(
                  tooltip: 'Ekspor Laporan PDF',
                  icon: const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: Color(0xFF0F172A),
                  ),
                  onPressed: widget.onOpenExportPdf ??
                      () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => BudgetExportPdfScreen(
                              onLihatPengeluaran: widget.onLihatPengeluaran,
                            ),
                          ),
                        );
                      },
                ),
              _AnalyticsNotificationBell(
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
            child: _buildBodyByState(
              viewModel: viewModel,
              activeDay: activeDay,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBodyByState({
    required BudgetViewModel viewModel,
    required int? activeDay,
  }) {
    switch (viewModel.analyticsState) {
      case BudgetUiState.loading:
        return const Center(
          child: CircularProgressIndicator(
            color: BudgetDesignTokens.brandBlue,
          ),
        );

      case BudgetUiState.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: BudgetDesignTokens.cardBackground,
                borderRadius: BorderRadius.circular(
                  BudgetDesignTokens.modalRadius,
                ),
                border: Border.all(color: BudgetDesignTokens.borderGrey),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 48,
                    color: BudgetDesignTokens.dangerRed,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    viewModel.errorMessage ??
                        'Terjadi kesalahan saat memuat data analitik.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BudgetDesignTokens.brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BudgetDesignTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: () => viewModel.loadBudgets(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          ),
        );

      case BudgetUiState.empty:
        return Column(
          children: [
            _AnalyticsPeriodHeader(
              selectedPeriod: viewModel.selectedPeriod,
              periodOptions: _buildRecentPeriodOptions(viewModel.selectedPeriod),
              onPeriodChanged: (String? period) =>
                  _handlePeriodChanged(viewModel, period),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: BudgetDesignTokens.cardBackground,
                      borderRadius: BorderRadius.circular(
                        BudgetDesignTokens.modalRadius,
                      ),
                      border: Border.all(color: BudgetDesignTokens.borderGrey),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: BudgetDesignTokens.brandBlue
                                .withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.insights_rounded,
                            size: 40,
                            color: BudgetDesignTokens.brandBlue,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Belum Ada Data Analitik',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Belum ada transaksi pengeluaran pada periode '
                          '${BudgetFormatters.formatPeriodLabel(viewModel.selectedPeriod)} '
                          'untuk ditampilkan pada heatmap dan grafik.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BudgetDesignTokens.mutedSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );

      case BudgetUiState.data:
        final DailySpendingList dailyItems = viewModel.dailySpendingSummaries;
        DailySpendingSummary? selectedDaySummary;
        if (activeDay != null) {
          for (final item in dailyItems) {
            if (item.day == activeDay) {
              selectedDaySummary = item;
              break;
            }
          }
        }

        return RefreshIndicator(
          color: BudgetDesignTokens.brandBlue,
          onRefresh: () => viewModel.loadBudgets(showLoading: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              // 1. Top Info Bar (Metric Card rounded-2xl)
              _TopSpendingMetricCard(viewModel: viewModel),
              const SizedBox(height: 16),

              // 2. Kalender Heatmap Harian (FR-19)
              _DailyHeatmapCard(
                periodMonthYear: viewModel.selectedPeriod,
                periodOptions:
                    _buildRecentPeriodOptions(viewModel.selectedPeriod),
                dailyItems: dailyItems,
                selectedDay: activeDay,
                selectedDaySummary: selectedDaySummary,
                onPeriodChanged: (String? period) =>
                    _handlePeriodChanged(viewModel, period),
                onDayTapped: (int day) {
                  setState(() {
                    _lastObservedPeriod = viewModel.selectedPeriod;
                    _selectedHeatmapDay =
                        (_selectedHeatmapDay == day) ? null : day;
                  });
                },
              ),
              const SizedBox(height: 16),

              // 3. Doughnut Pie Chart Top Pengeluaran (fl_chart)
              _TopSpendingDoughnutCard(
                categories: viewModel.topSpendingCategories,
                touchedIndex: _touchedPieIndex,
                onSliceTouched: (int index) {
                  if (_touchedPieIndex == index) return;
                  setState(() {
                    _touchedPieIndex = index;
                  });
                },
              ),
              const SizedBox(height: 18),

              // 4. Category Breakdown ListView
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Rincian per Kategori',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    '${viewModel.topSpendingCategories.length} kategori',
                    style: const TextStyle(
                      fontSize: 12,
                      color: BudgetDesignTokens.mutedSlate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              for (int i = 0; i < viewModel.topSpendingCategories.length; i++) ...[
                _CategorySpendingBreakdownCard(
                  item: viewModel.topSpendingCategories[i],
                  accentColor: _resolveChartSliceColor(
                    viewModel.topSpendingCategories[i],
                    i,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
    }
  }
}

Color _resolveChartSliceColor(CategorySpendingSummary item, int index) {
  final String? hex = item.categoryColor;
  if (hex != null && hex.trim().isNotEmpty) {
    return BudgetFormatters.resolveCategoryColor(hex);
  }
  return BudgetDesignTokens
      .chartPalette[index % BudgetDesignTokens.chartPalette.length];
}

class _AnalyticsNotificationBell extends StatelessWidget {
  final int alertCount;
  final VoidCallback onPressed;

  const _AnalyticsNotificationBell({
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

class _AnalyticsPeriodHeader extends StatelessWidget {
  final String selectedPeriod;
  final List<String> periodOptions;
  final ValueChanged<String?> onPeriodChanged;

  const _AnalyticsPeriodHeader({
    required this.selectedPeriod,
    required this.periodOptions,
    required this.onPeriodChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: BudgetDesignTokens.cardBackground,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Periode Laporan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
          _CompactPeriodDropdown(
            selectedPeriod: selectedPeriod,
            periodOptions: periodOptions,
            onChanged: onPeriodChanged,
          ),
        ],
      ),
    );
  }
}

class _CompactPeriodDropdown extends StatelessWidget {
  final String selectedPeriod;
  final List<String> periodOptions;
  final ValueChanged<String?> onChanged;

  const _CompactPeriodDropdown({
    required this.selectedPeriod,
    required this.periodOptions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.heatmapGrey,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedPeriod,
          isDense: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: Color(0xFF0F172A),
          ),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
          items: periodOptions.map((String period) {
            return DropdownMenuItem<String>(
              value: period,
              child: Text(BudgetFormatters.formatShortPeriodLabel(period)),
            );
          }).toList(growable: false),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _TopSpendingMetricCard extends StatelessWidget {
  final BudgetViewModel viewModel;

  const _TopSpendingMetricCard({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final double? changePct = viewModel.expenseChangePercentage;
    final String prevMonthName =
        BudgetFormatters.formatMonthOnly(viewModel.previousPeriodMonthYear);
    final String periodDisplay =
        BudgetFormatters.formatPeriodLabel(viewModel.selectedPeriod);

    final bool isIncrease = (changePct ?? 0.0) >= 0.0;
    final Color badgeBg = changePct == null
        ? BudgetDesignTokens.heatmapGrey
        : isIncrease
            ? BudgetDesignTokens.warningOrangeSoft
            : BudgetDesignTokens.successGreenSoft;
    final Color badgeTextColor = changePct == null
        ? BudgetDesignTokens.mutedSlate
        : isIncrease
            ? BudgetDesignTokens.warningOrange
            : BudgetDesignTokens.successGreen;

    final String badgeLabel;
    if (changePct == null) {
      badgeLabel = 'Periode awal';
    } else {
      final String arrow = isIncrease ? '↗' : '↘';
      badgeLabel = '$arrow ${changePct.abs().round()}% vs $prevMonthName';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.modalRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total Pengeluaran',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: BudgetDesignTokens.mutedSlate,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            BudgetFormatters.formatRupiah(viewModel.totalAllExpenses),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$periodDisplay - ${viewModel.periodTransactionCount} transaksi',
            style: const TextStyle(
              fontSize: 12,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyHeatmapCard extends StatelessWidget {
  final String periodMonthYear;
  final List<String> periodOptions;
  final DailySpendingList dailyItems;
  final int? selectedDay;
  final DailySpendingSummary? selectedDaySummary;
  final ValueChanged<String?> onPeriodChanged;
  final ValueChanged<int> onDayTapped;

  const _DailyHeatmapCard({
    required this.periodMonthYear,
    required this.periodOptions,
    required this.dailyItems,
    required this.selectedDay,
    required this.selectedDaySummary,
    required this.onPeriodChanged,
    required this.onDayTapped,
  });

  static const List<String> _weekdayLabels = <String>[
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  Color _resolveHeatmapColor(HeatmapIntensity intensity) {
    switch (intensity) {
      case HeatmapIntensity.none:
        return BudgetDesignTokens.heatmapGrey;
      case HeatmapIntensity.low:
        return BudgetDesignTokens.brandBlue;
      case HeatmapIntensity.medium:
        return BudgetDesignTokens.warningOrange;
      case HeatmapIntensity.high:
        return BudgetDesignTokens.dangerRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int leadingEmptyCells =
        dailyItems.isEmpty ? 0 : (dailyItems.first.date.weekday - 1);
    final int totalGridCells = leadingEmptyCells + dailyItems.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.modalRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Judul + Dropdown Bulan & Tahun ("Sep 2026")
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Kalender Pengeluaran',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              _CompactPeriodDropdown(
                selectedPeriod: periodMonthYear,
                periodOptions: periodOptions,
                onChanged: onPeriodChanged,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Header Nama Hari (Sen - Min)
          Row(
            children: _weekdayLabels.map((String label) {
              return Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: BudgetDesignTokens.mutedLight,
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 8),

          // Grid Kalender Harian
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalGridCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (BuildContext context, int index) {
              if (index < leadingEmptyCells) {
                return const SizedBox.shrink();
              }

              final DailySpendingSummary dayItem =
                  dailyItems[index - leadingEmptyCells];
              final bool isSelected = selectedDay == dayItem.day;
              final Color cellColor = _resolveHeatmapColor(dayItem.intensity);
              final Color textColor = dayItem.hasSpending
                  ? Colors.white
                  : BudgetDesignTokens.mutedSlate;

              return InkWell(
                onTap: () => onDayTapped(dayItem.day),
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: cellColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF0F172A)
                          : dayItem.hasSpending
                              ? Colors.transparent
                              : BudgetDesignTokens.borderGrey,
                      width: isSelected ? 2.0 : 1.0,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      dayItem.day.toString(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: dayItem.hasSpending || isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Legenda: "Rendah" -> "Tinggi" dengan kotak berkode warna
          const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Text(
                'Rendah',
                style: TextStyle(
                  fontSize: 11,
                  color: BudgetDesignTokens.mutedSlate,
                ),
              ),
              SizedBox(width: 6),
              _LegendSquare(
                color: BudgetDesignTokens.heatmapGrey,
                hasBorder: true,
              ),
              SizedBox(width: 4),
              _LegendSquare(color: BudgetDesignTokens.brandBlue),
              SizedBox(width: 4),
              _LegendSquare(color: BudgetDesignTokens.warningOrange),
              SizedBox(width: 4),
              _LegendSquare(color: BudgetDesignTokens.dangerRed),
              SizedBox(width: 6),
              Text(
                'Tinggi',
                style: TextStyle(
                  fontSize: 11,
                  color: BudgetDesignTokens.mutedSlate,
                ),
              ),
            ],
          ),

          // Panel Rincian Harian saat Tanggal Diketuk
          if (selectedDaySummary != null) ...[
            const SizedBox(height: 14),
            _SelectedDayDetailBox(summary: selectedDaySummary!),
          ],
        ],
      ),
    );
  }
}

class _LegendSquare extends StatelessWidget {
  final Color color;
  final bool hasBorder;

  const _LegendSquare({
    required this.color,
    this.hasBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        border: hasBorder
            ? Border.all(color: BudgetDesignTokens.borderGrey)
            : null,
      ),
    );
  }
}

class _SelectedDayDetailBox extends StatelessWidget {
  final DailySpendingSummary summary;

  const _SelectedDayDetailBox({required this.summary});

  @override
  Widget build(BuildContext context) {
    final String monthName =
        BudgetFormatters.formatPeriodLabel(summary.isoDateKey.substring(0, 7));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.heatmapGrey,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${summary.day} $monthName',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                BudgetFormatters.formatRupiah(summary.totalAmount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: BudgetDesignTokens.brandBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (summary.expenses.isEmpty)
            const Text(
              'Tidak ada transaksi pengeluaran pada tanggal ini.',
              style: TextStyle(
                fontSize: 12,
                color: BudgetDesignTokens.mutedSlate,
              ),
            )
          else
            Column(
              children: summary.expenses.map((ExpenseModel exp) {
                final String title = exp.merchantName.trim().isNotEmpty
                    ? exp.merchantName
                    : (exp.notes?.trim().isNotEmpty == true
                        ? exp.notes!
                        : (exp.categoryName ?? 'Pengeluaran'));
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        BudgetFormatters.formatRupiah(exp.amount),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(growable: false),
            ),
        ],
      ),
    );
  }
}

class _TopSpendingDoughnutCard extends StatelessWidget {
  final CategorySpendingList categories;
  final int touchedIndex;
  final ValueChanged<int> onSliceTouched;

  const _TopSpendingDoughnutCard({
    required this.categories,
    required this.touchedIndex,
    required this.onSliceTouched,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasValidTouch =
        touchedIndex >= 0 && touchedIndex < categories.length;
    final String centerTopLabel =
        hasValidTouch ? categories[touchedIndex].categoryName : 'Total';
    final String centerBottomValue = hasValidTouch
        ? '${categories[touchedIndex].roundedPercentage}%'
        : '100%';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.modalRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top Pengeluaran',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Doughnut Pie Chart (fl_chart)
              SizedBox(
                width: 156,
                height: 156,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 46,
                        pieTouchData: PieTouchData(
                          touchCallback: (
                            FlTouchEvent event,
                            PieTouchResponse? response,
                          ) {
                            if (!event.isInterestedForInteractions ||
                                response == null ||
                                response.touchedSection == null) {
                              onSliceTouched(-1);
                              return;
                            }
                            onSliceTouched(
                              response.touchedSection!.touchedSectionIndex,
                            );
                          },
                        ),
                        sections: List<PieChartSectionData>.generate(
                          categories.length,
                          (int index) {
                            final CategorySpendingSummary item =
                                categories[index];
                            final bool isTouched = index == touchedIndex;
                            final Color sliceColor =
                                _resolveChartSliceColor(item, index);

                            return PieChartSectionData(
                              value: item.totalAmount <= 0
                                  ? 0.01
                                  : item.totalAmount,
                              color: sliceColor,
                              radius: isTouched ? 32 : 26,
                              title: item.roundedPercentage >= 10
                                  ? '${item.roundedPercentage}%'
                                  : '',
                              titleStyle: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    // Teks Metrik Tengah Doughnut
                    SizedBox(
                      width: 78,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            centerTopLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: BudgetDesignTokens.mutedSlate,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            centerBottomValue,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),

              // Legend Kategori Vertikal di Kanan
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List<Widget>.generate(
                    categories.length,
                    (int index) {
                      final CategorySpendingSummary item = categories[index];
                      final Color dotColor =
                          _resolveChartSliceColor(item, index);

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${item.roundedPercentage}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategorySpendingBreakdownCard extends StatelessWidget {
  final CategorySpendingSummary item;
  final Color accentColor;

  const _CategorySpendingBreakdownCard({
    required this.item,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: accentColor.withValues(alpha: 0.14),
                child: Icon(
                  BudgetFormatters.resolveCategoryIcon(item.categoryIcon),
                  size: 19,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.categoryName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.transactionCount} transaksi (${item.roundedPercentage}%)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                BudgetFormatters.formatRupiah(item.totalAmount),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: item.progressRatio,
              minHeight: 7,
              backgroundColor: BudgetDesignTokens.heatmapGrey,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ),
    );
  }
}