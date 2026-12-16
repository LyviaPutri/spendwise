import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrResult {
  final double? amount;
  final String? merchant;
  final String rawText;
  final int durationMs;

  const OcrResult({
    required this.amount,
    required this.merchant,
    required this.rawText,
    required this.durationMs,
  });
}

class OcrService {
  static Future<OcrResult> scan(String imagePath) async {
    final stopwatch = Stopwatch()..start();

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(input);

      final lines = recognized.blocks.expand((b) => b.lines).toList();

      stopwatch.stop();
      return OcrResult(
        amount: _findTotal(lines),
        merchant: _findMerchant(lines),
        rawText: recognized.text,
        durationMs: stopwatch.elapsedMilliseconds,
      );
    } finally {
      await recognizer.close();
    }
  }

  static double? _parseAmount(String token) {
    var t = token;
    t = t.replaceFirst(RegExp(r'[.,]\d{2}$'), '');
    t = t.replaceAll(RegExp(r'[.,]'), '');
    return double.tryParse(t);
  }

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
    final hasKeyword = RegExp(r'[o0]ta[l1i]').hasMatch(low) ||
        low.contains('jumlah') ||
        low.contains('tagihan');
    const excluded = [
      'sub',
      'tunai',
      'kembali',
      'item',
      'qty',
      'disc',
      'diskon',
      'hemat',
    ];
    return hasKeyword && !excluded.any(low.contains);
  }

  static double _slope(List<TextLine> lines) {
    final slopes = <double>[];
    for (final line in lines) {
      final p = line.cornerPoints;
      final width = p[1].x - p[0].x;
      if (width > 0) slopes.add((p[1].y - p[0].y) / width);
    }
    if (slopes.isEmpty) return 0;
    slopes.sort();
    return slopes[slopes.length ~/ 2];
  }

  static List<double> _amountsBeside(
    TextLine label,
    List<TextLine> lines,
    double slope,
  ) {
    double rowY(TextLine l) =>
        l.boundingBox.center.dy - slope * l.boundingBox.center.dx;

    final p = label.cornerPoints;
    var bestDiff = (p[3].y - p[0].y) * 0.7;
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

    final found = <double>[];
    for (final line in lines) {
      if (!_isTotalLine(line.text)) continue;
      var amounts = _amountsIn(line.text);
      if (amounts.isEmpty) amounts = _amountsBeside(line, lines, slope);
      found.addAll(amounts);
    }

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

  static String? _findMerchant(List<TextLine> lines) {
    for (final line in lines.take(5)) {
      final letters = RegExp(r'[A-Za-z]').allMatches(line.text).length;
      if (letters >= 3) return line.text;
    }
    return null;
  }
}