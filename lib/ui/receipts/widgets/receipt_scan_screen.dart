import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spendwise/data/services/permission_service.dart';
import 'package:spendwise/modules/expense/screens/add_expense_screen.dart';
import '../../../data/services/ocr_service.dart';
import '../../../data/services/receipt_file_service.dart';
import '../../../data/services/receipt_guesser.dart';

class ReceiptScanScreen extends StatefulWidget {
  final ImageSource source;
  const ReceiptScanScreen({super.key, required this.source});

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen> {
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan(widget.source));
  }

  Future<void> _deletePhoto(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  Future<void> _scan(ImageSource source) async {
    if (source == ImageSource.camera) {
      final granted = await PermissionService.instance.ensureCamera(context);
      if (!mounted) return;
      if (!granted) {
        Navigator.pop(context);
        return;
      }
    }

    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (!mounted) return;
    if (picked == null) {
      Navigator.pop(context);
      return;
    }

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
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto gagal diproses, coba lagi')),
      );
      Navigator.pop(context);
      return;
    }

    final raw = result?.rawText ?? '';
    final merchant = result?.merchant ?? '';
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddExpenseScreen(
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

    if (saved != true) await _deletePhoto(path);

    if (saved == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Membaca struk...'),
          ],
        ),
      ),
    );
  }
}