import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ReceiptFileService {
  static Future<String> copyToAppDir(String sourcePath) async {
    final docsDir = await getApplicationDocumentsDirectory();

    final receiptsDir = Directory(p.join(docsDir.path, 'receipts'));
    if (!await receiptsDir.exists()) {
      await receiptsDir.create(recursive: true);
    }

    final ext = p.extension(sourcePath);
    final fileName = 'receipt_${DateTime.now().microsecondsSinceEpoch}$ext';
    final newPath = p.join(receiptsDir.path, fileName);

    await File(sourcePath).copy(newPath);
    return newPath;
  }
}