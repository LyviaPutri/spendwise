import 'budget_limit_model.dart';

/// Status ambang batas pemakaian anggaran (FR-16 & FR-21).
enum BudgetThresholdStatus {
  /// Pemakaian < 80% (Indikator Hijau #22C55E).
  safe,

  /// Pemakaian >= 80% dan < 100% (Indikator Oranye #F97316 - "Hampir habis").
  nearLimit,

  /// Pemakaian >= 100% (Indikator Merah #EF4444 - "Batas tercapai").
  limitReached,
}

extension BudgetThresholdStatusX on BudgetThresholdStatus {
  /// Label status sesuai spesifikasi desain Layar A-03 & A-04.
  String get label {
    switch (this) {
      case BudgetThresholdStatus.safe:
        return 'Aman';
      case BudgetThresholdStatus.nearLimit:
        return 'Hampir habis';
      case BudgetThresholdStatus.limitReached:
        return 'Batas tercapai';
    }
  }
}

/// Ringkasan kalkulasi pemakaian anggaran untuk satu kategori pada satu periode.
class BudgetSummary {
  final BudgetLimit budgetLimit;
  final double spentAmount;
  final double remainingAmount;
  final double usagePercentage;
  final BudgetThresholdStatus status;

  const BudgetSummary({
    required this.budgetLimit,
    required this.spentAmount,
    required this.remainingAmount,
    required this.usagePercentage,
    required this.status,
  });

  /// Menghitung seluruh metrik kuota dan status ambang secara konsisten
  /// dari objek [BudgetLimit] dan total pengeluaran [spentAmount].
  factory BudgetSummary.calculate({
    required BudgetLimit budgetLimit,
    required double spentAmount,
  }) {
    final double safeSpent = spentAmount < 0.0 ? 0.0 : spentAmount;
    final double limit = budgetLimit.monthlyLimit;
    final double remaining = limit - safeSpent;

    final double percentage;
    if (limit <= 0.0) {
      percentage = safeSpent > 0.0 ? 100.0 : 0.0;
    } else {
      percentage = (safeSpent / limit) * 100.0;
    }

    final BudgetThresholdStatus evaluatedStatus;
    if (percentage >= 100.0) {
      evaluatedStatus = BudgetThresholdStatus.limitReached;
    } else if (percentage >= 80.0) {
      evaluatedStatus = BudgetThresholdStatus.nearLimit;
    } else {
      evaluatedStatus = BudgetThresholdStatus.safe;
    }

    return BudgetSummary(
      budgetLimit: budgetLimit,
      spentAmount: safeSpent,
      remainingAmount: remaining,
      usagePercentage: percentage,
      status: evaluatedStatus,
    );
  }

  /// Batas anggaran bulanan kategori ini.
  double get monthlyLimit => budgetLimit.monthlyLimit;

  /// Sisa kuota yang dijepit minimal `0.0` (aman untuk tampilan sisa kuota UI).
  double get remainingQuotaClamped =>
      remainingAmount < 0.0 ? 0.0 : remainingAmount;

  /// Nominal kelebihan anggaran jika pemakaian melebihi `monthlyLimit`.
  double get overBudgetAmount =>
      spentAmount > monthlyLimit ? spentAmount - monthlyLimit : 0.0;

  /// Rasio `0.0` s.d. `1.0` untuk widget `LinearProgressIndicator`.
  double get progressRatio => (usagePercentage / 100.0).clamp(0.0, 1.0);

  /// Persentase bulat untuk tampilan label UI (contoh: `"84%"`).
  int get roundedPercentage => usagePercentage.round();

  bool get isSafe => status == BudgetThresholdStatus.safe;
  bool get isNearLimit => status == BudgetThresholdStatus.nearLimit;
  bool get isLimitReached => status == BudgetThresholdStatus.limitReached;

  /// True jika pemakaian sudah menyentuh >= 80% dan notifikasi peringatan 80%
  /// belum pernah dikirim untuk periode ini (`alert_80_sent == false`).
  bool get shouldTrigger80Alert =>
      usagePercentage >= 80.0 && !budgetLimit.alert80Sent;

  /// True jika pemakaian sudah menyentuh atau melampaui 100% batas anggaran.
  bool get shouldTrigger100Alert => usagePercentage >= 100.0;
}