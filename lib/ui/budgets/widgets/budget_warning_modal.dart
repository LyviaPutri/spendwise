import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';

/// Layar / Modal Peringatan Anggaran (Layar A-04 - FR-21).
/// Menampilkan peringatan batas tercapai (>= 100%) dan hampir habis (>= 80%).
class BudgetWarningModal extends StatelessWidget {
  final BudgetAlertList alerts;
  final VoidCallback? onLihatPengeluaran;

  const BudgetWarningModal({
    super.key,
    required this.alerts,
    this.onLihatPengeluaran,
  });

  /// Helper statis untuk menampilkan A-04 sebagai bottom sheet modal.
  static Future<void> show(
    BuildContext context, {
    required BudgetAlertList alerts,
    VoidCallback? onLihatPengeluaran,
  }) async {
    if (alerts.isEmpty) return;

    final BudgetViewModel viewModel = context.read<BudgetViewModel>();
    viewModel.consumePendingModalAlerts();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return BudgetWarningModal(
          alerts: alerts,
          onLihatPengeluaran: onLihatPengeluaran,
        );
      },
    );
  }

  void _handleClose(BuildContext context, {bool openExpenses = false}) {
    context.read<BudgetViewModel>().consumePendingModalAlerts();
    Navigator.of(context).pop();
    if (openExpenses && onLihatPengeluaran != null) {
      onLihatPengeluaran!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final BudgetAlertList exceededAlerts =
        alerts.where((a) => a.isExceeded).toList(growable: false);
    final BudgetAlertList warning80Alerts =
        alerts.where((a) => !a.isExceeded).toList(growable: false);

    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: BudgetDesignTokens.pageBackground,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(BudgetDesignTokens.modalRadius),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header A-04: Back Arrow + Judul "Peringatan Anggaran"
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Kembali',
                    onPressed: () => _handleClose(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Peringatan Anggaran',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: BudgetDesignTokens.borderGrey),

            // Isi Peringatan (Scrollable)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. State Conditional Error Box: Batas Tercapai (>= 100%)
                    for (final alert in exceededAlerts) ...[
                      _ExceededAlertCard(alert: alert),
                      const SizedBox(height: 12),
                    ],

                    // 2. Box Metrik Peringatan Utama: Hampir Habis (>= 80% & < 100%)
                    for (final alert in warning80Alerts) ...[
                      _NearLimitAlertCard(alert: alert),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),

            // Dua Tombol Aksi Utama A-04
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: BudgetDesignTokens.cardBackground,
                border: Border(
                  top: BorderSide(color: BudgetDesignTokens.borderGrey),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onLihatPengeluaran != null) ...[
                    ElevatedButton(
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
                      onPressed: () =>
                          _handleClose(context, openExpenses: true),
                      child: const Text(
                        'Lihat Pengeluaran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: BudgetDesignTokens.cardBackground,
                      foregroundColor: BudgetDesignTokens.brandBlue,
                      side: const BorderSide(
                        color: BudgetDesignTokens.brandBlue,
                        width: 1.2,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BudgetDesignTokens.cardRadius,
                        ),
                      ),
                    ),
                    onPressed: () => _handleClose(context),
                    child: const Text(
                      'Kelola Anggaran',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearLimitAlertCard extends StatelessWidget {
  final BudgetThresholdAlert alert;

  const _NearLimitAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final double ratio = (alert.usagePercentage / 100.0).clamp(0.0, 1.0);
    final String spentText = BudgetFormatters.formatRupiah(alert.spentAmount);
    final String limitText = BudgetFormatters.formatRupiah(alert.monthlyLimit);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.modalRadius),
        border: Border.all(
          color: BudgetDesignTokens.warningOrange.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BudgetDesignTokens.warningOrangeSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: BudgetDesignTokens.warningOrange,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Anggaran ${alert.categoryName} hampir mencapai batas',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$spentText dari $limitText telah digunakan.',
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
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BudgetDesignTokens.heatmapGrey,
              borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        alert.categoryName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Text(
                      '${alert.usagePercentage.round()}% Hampir habis',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: BudgetDesignTokens.warningOrange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: BudgetDesignTokens.borderGrey,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      BudgetDesignTokens.warningOrange,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Terpakai: $spentText',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                    Text(
                      'Limit: $limitText',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BudgetDesignTokens.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExceededAlertCard extends StatelessWidget {
  final BudgetThresholdAlert alert;

  const _ExceededAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final String spentText = BudgetFormatters.formatRupiah(alert.spentAmount);
    final String limitText = BudgetFormatters.formatRupiah(alert.monthlyLimit);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.cardBackground,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.modalRadius),
        border: Border.all(
          color: BudgetDesignTokens.dangerRed.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BudgetDesignTokens.dangerRedSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: BudgetDesignTokens.dangerRed,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Batas anggaran ${alert.categoryName} telah tercapai',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: BudgetDesignTokens.dangerRed,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pemakaian mencapai ${alert.usagePercentage.round()}% ($spentText dari $limitText).',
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
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: const LinearProgressIndicator(
              value: 1.0,
              minHeight: 8,
              backgroundColor: BudgetDesignTokens.dangerRedSoft,
              valueColor: AlwaysStoppedAnimation<Color>(
                BudgetDesignTokens.dangerRed,
              ),
            ),
          ),
        ],
      ),
    );
  }
}