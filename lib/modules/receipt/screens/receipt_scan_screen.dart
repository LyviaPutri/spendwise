import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../dummy_add_expense_screen.dart';
import '../services/ocr_service.dart';
import '../services/receipt_file_service.dart';

class ReceiptScanScreen extends StatefulWidget {
  const ReceiptScanScreen({super.key});

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _merchantController = TextEditingController();

  String? _imagePath; // foto di folder aplikasi yang BELUM disimpan
  OcrResult? _result;
  bool _isBusy = false;

  @override
  void dispose() {
    _deleteUnsavedPhoto(); // keluar tanpa simpan: foto dibuang
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  Future<void> _deleteUnsavedPhoto() async {
    final path = _imagePath;
    _imagePath = null;
    if (path == null) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  // Alur: ambil foto -> salin ke folder aplikasi -> OCR -> isi kolom
  Future<void> _scan(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return; // pengguna batal

    setState(() => _isBusy = true);
    try {
      await _deleteUnsavedPhoto(); // buang foto scan sebelumnya
      final savedPath = await ReceiptFileService.copyToAppDir(picked.path);
      _imagePath = savedPath;
      _result = null;
      _amountController.clear();
      _merchantController.clear();
      if (!mounted) {
        await _deleteUnsavedPhoto();
        return;
      }

      final result = await OcrService.scan(savedPath);
      if (!mounted) return;
      _result = result;
      _amountController.text = result.amount?.toStringAsFixed(0) ?? '';
      _merchantController.text = result.merchant ?? '';
    } catch (e) {
      debugPrint('Gagal scan: $e');
      if (mounted) _showMessage('Gagal memindai, isi manual atau foto ulang');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // Kirim hasil yang sudah dikoreksi ke form transaksi
  Future<void> _continue() async {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = double.tryParse(digits);
    if (amount == null || amount <= 0) {
      _showMessage('Nominal belum diisi');
      return;
    }

    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DummyAddExpenseScreen(
          initialAmount: amount,
          initialMerchant: _merchantController.text.trim(),
          receiptImagePath: _imagePath,
          initialSource: 'ocr',
        ),
      ),
    );

    if (!mounted || saved != true) return; // batal: tetap di layar koreksi
    setState(() {
      _imagePath = null; // sudah disimpan, jangan dihapus
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Struk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ElevatedButton.icon(
            onPressed: _isBusy ? null : () => _scan(ImageSource.camera),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Ambil Foto'),
          ),
          OutlinedButton.icon(
            onPressed: _isBusy ? null : () => _scan(ImageSource.gallery),
            icon: const Icon(Icons.photo),
            label: const Text('Pilih dari Galeri'),
          ),
          const SizedBox(height: 16),
          if (_isBusy)
            const Center(child: CircularProgressIndicator())
          else if (_imagePath != null) ...[
            Image.file(File(_imagePath!), height: 260, fit: BoxFit.contain),
            const SizedBox(height: 8),
            if (_result != null)
              Text('Waktu OCR: ${_result!.durationMs} ms'),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal (Rp)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _merchantController,
              decoration: const InputDecoration(
                labelText: 'Merchant',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _continue, child: const Text('Lanjut')),
          ],
        ],
      ),
    );
  }
}