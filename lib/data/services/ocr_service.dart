import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

// Hasil pemindaian satu foto struk
class OcrResult {
  final double? amount;    // nominal total hasil tebakan (null kalau tidak ketemu)
  final String? merchant;  // nama toko hasil tebakan (null kalau tidak ketemu)
  final String rawText;    // seluruh teks yang terbaca (untuk debug)
  final int durationMs;    // lama proses, untuk cek target NFR-02 (<= 2 detik)

  const OcrResult({
    required this.amount,
    required this.merchant,
    required this.rawText,
    required this.durationMs,
  });
}

class OcrService {
  // Baca teks dari foto struk secara lokal (tanpa internet), lalu tebak
  // nominal total dan nama toko.
  static Future<OcrResult> scan(String imagePath) async {
    final stopwatch = Stopwatch()..start();

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(input);

      // Semua baris beserta posisinya di foto
      final lines = recognized.blocks.expand((b) => b.lines).toList();

      stopwatch.stop();
      return OcrResult(
        amount: _findTotal(lines),
        merchant: _findMerchant(lines),
        rawText: recognized.text,
        durationMs: stopwatch.elapsedMilliseconds,
      );
    } finally {
      // Wajib ditutup supaya memori model OCR dilepas
      await recognizer.close();
    }
  }

  // Ubah teks seperti "25.000", "38,200", "25.000,00" jadi angka double
  static double? _parseAmount(String token) {
    var t = token;
    // Kalau diakhiri 2 digit desimal (",00" atau ".00"), buang bagian itu
    t = t.replaceFirst(RegExp(r'[.,]\d{2}$'), '');
    // Sisa titik dan koma dianggap pemisah ribuan
    t = t.replaceAll(RegExp(r'[.,]'), '');
    return double.tryParse(t);
  }

  // Ambil semua angka "masuk akal" dari satu baris (100 s/d 100 juta)
  static List<double> _amountsIn(String line) {
    final result = <double>[];
    for (final m in RegExp(r'\d[\d.,]*').allMatches(line)) {
      final value = _parseAmount(m.group(0)!);
      if (value != null && value >= 100 && value <= 100000000) {
        result.add(value);
      }
    }
    return result;
  }

  static bool _isTotalLine(String text) {
    final low = text.toLowerCase();
    // "ota" + l/1/i: tetap cocok walau huruf T salah baca atau hilang
    final hasKeyword = RegExp(r'[o0]ta[l1i]').hasMatch(low) ||
        low.contains('jumlah') ||
        low.contains('tagihan');
    const excluded = [
      'sub', 'tunai', 'kembali',
      'item', 'qty', 'disc', 'diskon', 'hemat',
    ];
    return hasKeyword && !excluded.any(low.contains);
  }

  // Kemiringan foto: nilai tengah dari kemiringan semua baris
  static double _slope(List<TextLine> lines) {
    final slopes = <double>[];
    for (final line in lines) {
      final p = line.cornerPoints; // 0 = kiri atas, 1 = kanan atas
      final width = p[1].x - p[0].x;
      if (width > 0) slopes.add((p[1].y - p[0].y) / width);
    }
    if (slopes.isEmpty) return 0;
    slopes.sort();
    return slopes[slopes.length ~/ 2];
  }

  // Cari angka yang sebaris (sejajar) di sebelah kanan label
  static List<double> _amountsBeside(
      TextLine label, List<TextLine> lines, double slope) {
    // Posisi tinggi baris setelah kemiringan "diluruskan"
    double rowY(TextLine l) =>
        l.boundingBox.center.dy - slope * l.boundingBox.center.dx;

    final p = label.cornerPoints;
    var bestDiff = (p[3].y - p[0].y) * 0.7; // toleransi dari tinggi huruf
    var best = <double>[];

    for (final other in lines) {
      if (other.boundingBox.center.dx <= label.boundingBox.center.dx) continue;
      final amounts = _amountsIn(other.text);
      final diff = (rowY(other) - rowY(label)).abs();
      if (amounts.isNotEmpty && diff < bestDiff) {
        bestDiff = diff;
        best = amounts;
      }
    }
    return best;
  }

  static double? _findTotal(List<TextLine> lines) {
    final slope = _slope(lines);

    // 1. Cari baris TOTAL, angkanya bisa di baris itu atau di sebelah kanannya
    final found = <double>[];
    for (final line in lines) {
      if (!_isTotalLine(line.text)) continue;
      var amounts = _amountsIn(line.text);
      if (amounts.isEmpty) amounts = _amountsBeside(line, lines, slope);
      found.addAll(amounts);
    }

        // 2. Cadangan: ambil angka terbesar yang berformat uang (ada titik/koma ribuan)
    if (found.isEmpty) {
      final money = RegExp(r'\d{1,3}([.,]\d{3})+');
      for (final line in lines) {
        for (final m in money.allMatches(line.text)) {
          found.addAll(_amountsIn(m.group(0)!));
        }
      }
    }
    
    if (found.isEmpty) return null;
    found.sort();
    return found.last;
  }

  // Nama toko biasanya ada di baris paling atas dan berupa huruf
  static String? _findMerchant(List<TextLine> lines) {
    for (final line in lines.take(5)) {
      final letters = RegExp(r'[A-Za-z]').allMatches(line.text).length;
      if (letters >= 3) return line.text;
    }
    return null;
  }
}