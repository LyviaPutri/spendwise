class ReceiptGuesser {
  static const Map<int, List<String>> _categories = {
    1: ['roti', 'rotio', 'kopi', 'coffee', 'cafe', 'resto', 'bakery', 'ayam',
        'nasi', 'mie', 'bakso', 'kfc', 'mcdonald'],
    2: ['spbu', 'pertamina', 'pertalite', 'pertamax', 'parkir', 'tol',
        'goride', 'gocar', 'grabbike', 'grabcar'],
    3: ['indomaret', 'alfamart', 'minimarket', 'supermarket', 'swalayan',
        'mart'],
    4: ['cinema', 'xxi', 'cgv', 'bioskop', 'karaoke', 'timezone'],
  };

  static const Map<String, int> _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'mei': 5, 'may': 5,
    'jun': 6, 'jul': 7, 'agu': 8, 'agt': 8, 'aug': 8, 'sep': 9,
    'okt': 10, 'oct': 10, 'nov': 11, 'des': 12, 'dec': 12,
  };

  static bool _hasWord(String text, List<String> words) =>
      words.any((w) => RegExp('\\b$w\\b').hasMatch(text.toLowerCase()));

  static int categoryId(String merchant, String rawText) {
    for (final text in [merchant, rawText]) {
      for (final entry in _categories.entries) {
        if (_hasWord(text, entry.value)) return entry.key;
      }
    }
    return 5;
  }

  static String paymentMethod(String rawText) {
    const nonCash = ['debit', 'kredit', 'qris', 'gopay', 'ovo', 'dana',
        'shopeepay', 'non.?tunai'];
    return _hasWord(rawText, nonCash) ? 'Non-Tunai' : 'Tunai';
  }

  static DateTime? _valid(int year, int month, int day) {
    if (year < 100) year += 2000;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final result = DateTime(year, month, day);
    if (result.day != day || result.month != month) return null;
    if (year < 2020 || result.isAfter(DateTime.now())) return null;
    return result;
  }

  static DateTime? date(String rawText) {
    final text = rawText
        .replaceAll(RegExp(r'(?<=\d)[oO](?=\d)'), '0')
        .replaceAllMapped(RegExp(r'\s*([/\-.])\s*'), (m) => m.group(1)!);

    for (final m in RegExp(r'\b(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})\b')
        .allMatches(text)) {
      final r = _valid(int.parse(m.group(1)!), int.parse(m.group(2)!),
          int.parse(m.group(3)!));
      if (r != null) return r;
    }

    for (final m in RegExp(r'\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})\b')
        .allMatches(text)) {
      final r = _valid(int.parse(m.group(3)!), int.parse(m.group(2)!),
          int.parse(m.group(1)!));
      if (r != null) return r;
    }

    for (final m in RegExp(
            r'\b(\d{1,2})[\s\-/.]*([A-Za-z]{3,9})[\s\-/.,]*(\d{4}|\d{2})\b')
        .allMatches(text)) {
      final month = _months[m.group(2)!.toLowerCase().substring(0, 3)];
      if (month == null) continue;
      final r = _valid(int.parse(m.group(3)!), month, int.parse(m.group(1)!));
      if (r != null) return r;
    }

    return null;
  }
}