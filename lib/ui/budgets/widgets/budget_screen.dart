import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/ui/budgets/widgets/budget_form_sheet.dart';
import 'package:spendwise/ui/budgets/widgets/budget_warning_modal.dart';
import 'package:spendwise/ui/budgets/widgets/budget_analytics_screen.dart';

/// Layar A-03: Kelola Batas Anggaran Bulanan (FR-15, FR-16, FR-17, FR-18, FR-21).
class BudgetScreen extends StatefulWidget {
  final VoidCallback? onLihatPengeluaran;
  final VoidCallback? onOpenAnalytics;

  const BudgetScreen({
    super.key,
    this.onLihatPengeluaran,
    this.onOpenAnalytics,
  });

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  bool _isShowingAutoModal = false;

  void _scheduleAutoWarningModalIfNeeded(BudgetViewModel viewModel) {
    if (_isShowingAutoModal || viewModel.pendingModalAlerts.isEmpty) {
      return;
    }

    final BudgetAlertList alertsSnapshot =
        BudgetAlertList.of(viewModel.pendingModalAlerts);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _isShowingAutoModal) return;
      _isShowingAutoModal = true;
      try {
        await BudgetWarningModal.show(
          context,
          alerts: alertsSnapshot,
          onLihatPengeluaran: widget.onLihatPengeluaran,
        );
      } finally {
        _isShowingAutoModal = false;
      }
    });
  }

  Future<void> _openAddBudgetForm(BudgetViewModel viewModel) async {
    final Set<int> existingIds = viewModel.summaries
        .map((BudgetSummary s) => s.budgetLimit.categoryId)
        .toSet();

    final bool? saved = await BudgetFormSheet.show(
      context,
      periodMonthYear: viewModel.selectedPeriod,
      existingCategoryIds: existingIds,
    );

    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Batas anggaran berhasil disimpan.'),
        backgroundColor: BudgetDesignTokens.successGreen,
      ),
    );
  }

  Future<void> _openEditBudgetForm(
    BudgetViewModel viewModel,
    BudgetLimit limit,
  ) async {
    final bool? updated = await BudgetFormSheet.show(
      context,
      periodMonthYear: viewModel.selectedPeriod,
      existingBudget: limit,
    );

    if (!mounted || updated != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Batas anggaran berhasil diperbarui.'),
        backgroundColor: BudgetDesignTokens.successGreen,
      ),
    );
  }

  Future<void> _confirmAndDeleteBudget(
    BudgetViewModel viewModel,
    BudgetLimit limit,
  ) async {
    final int? budgetId = limit.id;
    if (budgetId == null) return;

    final String categoryName = limit.categoryName ?? 'kategori ini';
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                BudgetDesignTokens.modalRadius,
              ),
            ),
            title: const Text('Hapus Batas Anggaran?'),
            content: Text(
              'Batas anggaran untuk $categoryName pada bulan '
              '${BudgetFormatters.formatPeriodLabel(limit.periodMonthYear)} '
              'akan dihapus.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BudgetDesignTokens.dangerRed,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted || !confirmed) return;

    final bool deleted = await viewModel.deleteBudget(budgetId);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? 'Batas anggaran $categoryName berhasil dihapus.'
              : (viewModel.errorMessage ?? 'Gagal menghapus batas anggaran.'),
        ),
        backgroundColor: deleted
            ? BudgetDesignTokens.successGreen
            : BudgetDesignTokens.dangerRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();

    return ListenableBuilder(
      listenable: viewModel,
      builder: (BuildContext context, Widget? child) {
        _scheduleAutoWarningModalIfNeeded(viewModel);

        return Scaffold(
          backgroundColor: BudgetDesignTokens.pageBackground,
          appBar: AppBar(
            backgroundColor: BudgetDesignTokens.cardBackground,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'Anggaran',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
            actions: [
              if (widget.onOpenAnalytics != null)
                IconButton(
                  tooltip: 'Visual Analitik',
                  icon: const Icon(
                    Icons.pie_chart_outline_rounded,
                    color: Color(0xFF0F172A),
                  ),
                  onPressed: widget.onOpenAnalytics ??
                      () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => BudgetAnalyticsScreen(
                              onLihatPengeluaran: widget.onLihatPengeluaran,
                            ),
                          ),
                        );
                      },
                  ),
              _NotificationBellButton(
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
            child: Column(
              children: [
                // Pemilih Periode Bulanan (YYYY-MM)
                _PeriodSelectorBar(
                  periodMonthYear: viewModel.selectedPeriod,
                  onPreviousMonth: () => viewModel.changePeriod(
                    BudgetFormatters.shiftPeriodMonth(
                      viewModel.selectedPeriod,
                      -1,
                    ),
                  ),
                  onNextMonth: () => viewModel.changePeriod(
                    BudgetFormatters.shiftPeriodMonth(
                      viewModel.selectedPeriod,
                      1,
                    ),
                  ),
                ),

                // Konten Utama 4 Status (loading, error, empty, data)
                Expanded(
                  child: _buildBodyByState(viewModel),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBodyByState(BudgetViewModel viewModel) {
    switch (viewModel.state) {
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
                        'Terjadi kesalahan saat memuat data anggaran.',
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
        return Center(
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
                      color: BudgetDesignTokens.brandBlue.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 40,
                      color: BudgetDesignTokens.brandBlue,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Belum Ada Batas Anggaran',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Atur batas pengeluaran bulanan untuk periode '
                    '${BudgetFormatters.formatPeriodLabel(viewModel.selectedPeriod)} '
                    'agar SpendWise dapat mengingatkanmu sebelum boros.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: BudgetDesignTokens.mutedSlate,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BudgetDesignTokens.brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            BudgetDesignTokens.cardRadius,
                          ),
                        ),
                      ),
                      onPressed: () => _openAddBudgetForm(viewModel),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text(
                        'Tambah Anggaran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

      case BudgetUiState.data:
        return RefreshIndicator(
          color: BudgetDesignTokens.brandBlue,
          onRefresh: () => viewModel.loadBudgets(showLoading: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              // Kartu Ringkasan Utama Bulanan (rounded-2xl)
              _MonthlySummaryCard(viewModel: viewModel),
              const SizedBox(height: 18),

              // Header Daftar Kategori
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Rincian Anggaran per Kategori',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    '${viewModel.summaries.length} kategori',
                    style: const TextStyle(
                      fontSize: 12,
                      color: BudgetDesignTokens.mutedSlate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Daftar Kartu Kategori (rounded-xl)
              for (final summary in viewModel.summaries) ...[
                _BudgetCategoryCard(
                  summary: summary,
                  onEdit: () =>
                      _openEditBudgetForm(viewModel, summary.budgetLimit),
                  onDelete: () =>
                      _confirmAndDeleteBudget(viewModel, summary.budgetLimit),
                ),
                const SizedBox(height: 10),
              ],

              const SizedBox(height: 8),

              // Tombol Utama Halaman: + Tambah Anggaran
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
                  onPressed: () => _openAddBudgetForm(viewModel),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'Tambah Anggaran',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _NotificationBellButton extends StatelessWidget {
  final int alertCount;
  final VoidCallback onPressed;

  const _NotificationBellButton({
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

class _PeriodSelectorBar extends StatelessWidget {
  final String periodMonthYear;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  const _PeriodSelectorBar({
    required this.periodMonthYear,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: BudgetDesignTokens.cardBackground,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: BudgetDesignTokens.heatmapGrey,
          borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Bulan Sebelumnya',
              onPressed: onPreviousMonth,
            ),
            Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 16,
                  color: BudgetDesignTokens.brandBlue,
                ),
                const SizedBox(width: 8),
                Text(
                  BudgetFormatters.formatPeriodLabel(periodMonthYear),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Bulan Berikutnya',
              onPressed: onNextMonth,
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlySummaryCard extends StatelessWidget {
  final BudgetViewModel viewModel;

  const _MonthlySummaryCard({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final String monthName =
        BudgetFormatters.formatMonthOnly(viewModel.selectedPeriod);
    final int overallPercent = viewModel.totalUsagePercentage.round();

    final Color mainBarColor;
    if (viewModel.totalUsagePercentage >= 100.0) {
      mainBarColor = BudgetDesignTokens.dangerRed;
    } else if (viewModel.totalUsagePercentage >= 80.0) {
      mainBarColor = BudgetDesignTokens.warningOrange;
    } else {
      mainBarColor = BudgetDesignTokens.brandBlue;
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
          // Grid 2x2 Metrik Utama Bulanan
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Total Anggaran $monthName',
                  value: BudgetFormatters.formatRupiah(
                    viewModel.totalMonthlyLimit,
                  ),
                  sublabel: monthName,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: 'Terpakai',
                  value: BudgetFormatters.formatRupiah(
                    viewModel.totalMonthlySpent,
                  ),
                  sublabel: monthName,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Sisa Kuota',
                  value: BudgetFormatters.formatRupiah(
                    viewModel.totalRemainingBudget,
                  ),
                  sublabel: 'Tersedia bulan ini',
                  compact: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: 'Total Pengeluaran',
                  value: BudgetFormatters.formatRupiah(
                    viewModel.totalAllExpenses,
                  ),
                  sublabel: 'Semua kategori',
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Progress Bar Utama Tebal
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: viewModel.overallProgressRatio,
              minHeight: 10,
              backgroundColor: BudgetDesignTokens.borderGrey,
              valueColor: AlwaysStoppedAnimation<Color>(mainBarColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$overallPercent% dari total anggaran terpakai',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String sublabel;
  final bool compact;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.sublabel,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.heatmapGrey,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: BudgetDesignTokens.mutedSlate,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 15 : 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sublabel,
            style: const TextStyle(
              fontSize: 11,
              color: BudgetDesignTokens.mutedLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetCategoryCard extends StatelessWidget {
  final BudgetSummary summary;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BudgetCategoryCard({
    required this.summary,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final BudgetLimit limit = summary.budgetLimit;
    final Color categoryColor =
        BudgetFormatters.resolveCategoryColor(limit.categoryColor);

    final Color barColor;
    final Color badgeBgColor;
    final Color badgeTextColor;

    if (summary.isLimitReached) {
      barColor = BudgetDesignTokens.dangerRed;
      badgeBgColor = BudgetDesignTokens.dangerRedSoft;
      badgeTextColor = BudgetDesignTokens.dangerRed;
    } else if (summary.isNearLimit) {
      barColor = BudgetDesignTokens.warningOrange;
      badgeBgColor = BudgetDesignTokens.warningOrangeSoft;
      badgeTextColor = BudgetDesignTokens.warningOrange;
    } else {
      barColor = BudgetDesignTokens.successGreen;
      badgeBgColor = BudgetDesignTokens.successGreenSoft;
      badgeTextColor = BudgetDesignTokens.successGreen;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(
          color: summary.isLimitReached
              ? BudgetDesignTokens.dangerRed.withValues(alpha: 0.4)
              : summary.isNearLimit
                  ? BudgetDesignTokens.warningOrange.withValues(alpha: 0.4)
                  : BudgetDesignTokens.borderGrey,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: categoryColor.withValues(alpha: 0.14),
                child: Icon(
                  BudgetFormatters.resolveCategoryIcon(limit.categoryIcon),
                  size: 20,
                  color: categoryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      limit.categoryName ?? 'Kategori',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${BudgetFormatters.formatRupiah(summary.spentAmount)} / '
                      '${BudgetFormatters.formatRupiah(summary.monthlyLimit)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
              // Badge Kondisi
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  summary.status.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress Bar Tebal per Kategori
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: summary.progressRatio,
              minHeight: 8,
              backgroundColor: BudgetDesignTokens.borderGrey,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 10),

          // Baris Bawah: Persentase Terpakai + Tombol Edit & Hapus
          Row(
            children: [
              Text(
                '${summary.roundedPercentage}% terpakai',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: barColor,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: BudgetDesignTokens.brandBlue,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BudgetDesignTokens.brandBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: BudgetDesignTokens.dangerRed,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Hapus',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BudgetDesignTokens.dangerRed,
                        ),
                      ),
                    ],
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