import 'package:spendwise/domain/models/budget_limit_model.dart';

/// Kontrak abstrak akses data untuk entitas [BudgetLimit] (tabel `budget_limits`).
///
/// Mengikuti aturan arsitektur SpendWise:
/// - Satu repository bertanggung jawab atas satu jenis sumber data (`budget_limits`).
/// - Repository tidak memanggil repository lain (agregasi lintas `expenses`
///   dilakukan pada `CalculateBudgetUsageUseCase`).
/// - Implementasi konkret wajib menerapkan pola offline-first (`is_synced` &
///   soft-delete `is_deleted = 1` sebelum sinkronisasi server).
abstract class BudgetRepository {
  /// Mengambil seluruh batas anggaran aktif (`is_deleted == 0`) pada periode
  /// tertentu dengan format `'YYYY-MM'` (contoh: `'2026-09'`).
  Future<List<BudgetLimit>> getBudgetsByPeriod(String periodMonthYear);

  /// Mengambil satu batas anggaran berdasarkan [id] lokal (untuk deep-link
  /// notifikasi `budget_alert` dengan `itemId`).
  Future<BudgetLimit?> getBudgetById(int id);

  /// Mengambil batas anggaran aktif untuk kombinasi [categoryId] dan
  /// [periodMonthYear] (`'YYYY-MM'`), atau `null` jika belum diatur.
  Future<BudgetLimit?> getBudgetByCategoryAndPeriod({
    required int categoryId,
    required String periodMonthYear,
  });

  /// Menyimpan batas anggaran baru (FR-15) ke SQLite (`is_synced = 0`) lalu
  /// mencoba menyinkronkannya ke server. Mengembalikan ID baris lokal.
  Future<int> saveBudget(BudgetLimit budgetLimit);

  /// Memperbarui nominal/data batas anggaran yang sudah ada (FR-17) di SQLite
  /// (`is_synced = 0`) lalu mencoba menyinkronkannya ke server.
  Future<bool> updateBudget(BudgetLimit budgetLimit);

  /// Menandai batas anggaran sebagai dihapus (`is_deleted = 1`, `is_synced = 0`)
  /// di SQLite lalu menyinkronkan penghapusan ke server (FR-18 & FR-23).
  Future<bool> deleteBudget(int id);

  /// Memperbarui status `alert_80_sent = 1` setelah peringatan 80% dikirim
  /// agar notifikasi tidak muncul berulang kali pada periode yang sama (FR-21).
  Future<bool> markAlert80Sent(int id, {bool sent = true});

  /// Menyinkronkan ulang seluruh perubahan tertunda (`is_synced == 0`,
  /// termasuk record `is_deleted == 1`) ke server REST API.
  /// Mengembalikan jumlah baris yang berhasil disinkronkan.
  Future<int> syncPendingBudgets();
}