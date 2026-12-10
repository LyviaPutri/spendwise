// Menebak isian form dari teks struk. Bukan AI, cuma pencocokan kata/pola.
class ReceiptGuesser {
  // Angka = id kategori di database Modul 1
  static const Map<int, List<String>> _categories = {
    1: ['roti', 'rotio', 'kopi', 'coffee', 'cafe', 'resto', 'bakery', 'ayam',
        'nasi', 'mie', 'bakso', 'kfc', 'mcdonald'], // Makanan
    2: ['spbu', 'pertamina', 'pertalite', 'pertamax', 'parkir', 'tol',
        'goride', 'gocar', 'grabbike', 'grabcar'], // Transport
    3: ['indomaret', 'alfamart', 'minimarket', 'supermarket', 'swalayan',
        'mart'], // Belanja
    4: ['cinema', 'xxi', 'cgv', 'bioskop', 'karaoke', 'timezone'], // Hiburan
  };

  // \b = harus kata utuh, supaya "tol" tidak cocok dengan "botol"
  static bool _hasWord(String text, List<String> words) =>
      words.any((w) => RegExp('\\b$w\\b').hasMatch(text.toLowerCase()));

  static int categoryId(String merchant, String rawText) {
    // Nama toko dicek dulu, baru seluruh teks struk
    for (final text in [merchant, rawText]) {
      for (final entry in _categories.entries) {
        if (_hasWord(text, entry.value)) return entry.key;
      }
    }
    return 5; // Lainnya
  }

  static String paymentMethod(String rawText) {
    const nonCash = ['debit', 'kredit', 'qris', 'gopay', 'ovo', 'dana',
        'shopeepay', 'non.?tunai'];
    return _hasWord(rawText, nonCash) ? 'Non-Tunai' : 'Tunai';
  }

  // Cari tanggal berformat hari/bulan/tahun, misalnya 14/10/2026
  static DateTime? date(String rawText) {
    final pattern =
        RegExp(r'\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})\b');
    for (final m in pattern.allMatches(rawText)) {
      final day = int.parse(m.group(1)!);
      final month = int.parse(m.group(2)!);
      var year = int.parse(m.group(3)!);
      if (year < 100) year += 2000;
      final result = DateTime(year, month, day);
      // Tolak tanggal ngawur (bulan 13, tanggal 40) atau di masa depan
      if (result.day == day &&
          result.month == month &&
          year >= 2020 &&
          !result.isAfter(DateTime.now())) {
        return result;
      }
    }
    return null;
  }
}