import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spendwise/ui/receipts/widgets/dummy_add_expense_screen.dart';
import '../../../data/services/ocr_service.dart';
import '../../../data/services/receipt_file_service.dart';
import '../../../data/services/receipt_guesser.dart';

class ReceiptScanScreen extends StatefulWidget {
  const ReceiptScanScreen({super.key});

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isBusy = false;

  Future<void> _deletePhoto(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  // Alur: ambil foto -> OCR -> langsung ke form transaksi
  Future<void> _scan(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return; // pengguna batal

    setState(() => _isBusy = true);
    String? path;
    OcrResult? result;
    try {
      path = await ReceiptFileService.copyToAppDir(picked.path);
      result = await OcrService.scan(path);
      debugPrint('Waktu OCR: ${result.durationMs} ms');
    } catch (e) {
      debugPrint('Gagal scan: $e');
    }

    if (!mounted) {
      if (path != null) await _deletePhoto(path);
      return;
    }
    setState(() => _isBusy = false);
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto gagal diproses, coba lagi')),
      );
      return;
    }

    // Kalau OCR gagal, form tetap terbuka dan bisa diisi manual
    final raw = result?.rawText ?? '';
    final merchant = result?.merchant ?? '';
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DummyAddExpenseScreen(
          initialAmount: result?.amount,
          initialMerchant: merchant,
          initialCategoryId: ReceiptGuesser.categoryId(merchant, raw),
          initialPaymentMethod: ReceiptGuesser.paymentMethod(raw),
          initialDate: ReceiptGuesser.date(raw),
          receiptImagePath: path,
          initialSource: 'ocr',
        ),
      ),
    );

    // Keluar dari form tanpa simpan: foto dibuang
    if (saved != true) await _deletePhoto(path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Struk')),
      body: Center(
        child: _isBusy
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _scan(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Ambil Foto'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _scan(ImageSource.gallery),
                    icon: const Icon(Icons.photo),
                    label: const Text('Pilih dari Galeri'),
                  ),
                ],
              ),
      ),
    );
  }
}