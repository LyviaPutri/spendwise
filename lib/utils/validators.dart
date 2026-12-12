/// Kumpulan validator form terpusat untuk aplikasi SpendWise.
class SpendWiseValidators {
  const SpendWiseValidators._();

  /// Mengubah teks input nominal (mis. `"500000"` atau `"500.000"`) menjadi `double`.
  static double? parseCurrencyInput(String? rawValue) {
    if (rawValue == null) return null;
    final String digitsOnly = rawValue.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return null;
    return double.tryParse(digitsOnly);
  }

  /// Validasi nominal batas anggaran: wajib diisi dan bernilai > 0.
  static String? validatePositiveAmount(
    String? rawValue, {
    String fieldLabel = 'Batas anggaran',
  }) {
    if (rawValue == null || rawValue.trim().isEmpty) {
      return '$fieldLabel wajib diisi.';
    }
    final double? parsed = parseCurrencyInput(rawValue);
    if (parsed == null) {
      return '$fieldLabel harus berupa angka yang valid.';
    }
    if (parsed <= 0) {
      return '$fieldLabel harus lebih besar dari Rp0.';
    }
    if (parsed > 100000000000) {
      return '$fieldLabel terlalu besar.';
    }
    return null;
  }

  /// Validasi pemilihan kategori pada form batas anggaran.
  static String? validateCategorySelection(int? categoryId) {
    if (categoryId == null || categoryId <= 0) {
      return 'Silakan pilih kategori terlebih dahulu.';
    }
    return null;
  }

  /// Validasi format periode standar `YYYY-MM`.
  static String? validatePeriodMonthYear(String? period) {
    if (period == null || period.trim().isEmpty) {
      return 'Periode anggaran wajib diisi.';
    }
    final RegExp pattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');
    if (!pattern.hasMatch(period.trim())) {
      return 'Format periode harus YYYY-MM (contoh: 2026-09).';
    }
    return null;
  }
}