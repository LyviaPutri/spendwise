import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spendwise/ui/receipts/widgets/dummy_expense.dart';
import 'package:spendwise/domain/models/receipt_model.dart';
import 'receipt_review_screen.dart';
import 'receipt_gallery_screen.dart';
import 'receipt_edit_screen.dart';
import '../../../data/repositories/receipt_repository.dart';
import '../../../data/services/receipt_file_service.dart';
import '../../../data/services/receipt_validator.dart';
import '../../../data/services/receipt_notification_service.dart';
import 'package:spendwise/data/services/permission_service.dart';

class ExpenseDetailScreen extends StatefulWidget {
  final Expense expense; 
  const ExpenseDetailScreen({super.key, required this.expense});

  @override
  State<ExpenseDetailScreen> createState() => _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends State<ExpenseDetailScreen> {
  static const int _maxReceipts = 3;

  final List<Receipt> _receipts = [];
  final ImagePicker _picker = ImagePicker();
  final ReceiptRepository _repo = ReceiptRepository();

  @override
  void initState() {
    super.initState();
    _loadReceipts();
  }

  Future<void> _loadReceipts() async {
    final data = await _repo.getByExpense(widget.expense.id);
    if (!mounted) return;
    setState(() {
      _receipts
        ..clear()
        ..addAll(data);
    });
  }

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  int _remainingQuota() {
    final int remaining = _maxReceipts - _receipts.length;
    if (remaining <= 0) {
      _showMessage('Maksimal $_maxReceipts lampiran per transaksi',
          isError: true);
    }
    return remaining;
  }

  Future<void> _attachFromGallery() async {
    final int remaining = _remainingQuota();
    if (remaining <= 0) return;

    List<XFile> picked;
    if (remaining == 1) {
      final single = await _picker.pickImage(source: ImageSource.gallery);
      picked = single == null ? [] : [single];
    } else {
      picked = await _picker.pickMultiImage(limit: remaining);
    }
    if (!mounted) return;

    await _processPicked(picked, remaining);
  }
  Future<void> _attachFromCamera() async {
    final int remaining = _remainingQuota();
    if (remaining <= 0) return;

    final granted = await PermissionService.instance.ensureCamera(context);
    if (!mounted) return;
    if (!granted) return;

    final photo = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (!mounted) return;

    await _processPicked(photo == null ? [] : [photo], remaining);
  }

    Future<void> _processPicked(List<XFile> picked, int remaining) async {
    if (picked.isEmpty) {
      _showMessage('Tidak ada foto dipilih');
      return;
    }

    if (picked.length > remaining) {
      picked = picked.sublist(0, remaining);
      _showMessage('Hanya $remaining foto yang diambil (sisa kuota)');
    }

    final validation = await ReceiptValidator.filterValid(picked);
    if (!mounted) return;

    if (validation.rejected > 0) {
      _showMessage(
          '${validation.rejected} foto ditolak (harus JPG/PNG, maks 5 MB)',
          isError: true);
    }
    final validPaths = validation.validPaths;
    if (validPaths.isEmpty) return;

    final result = await Navigator.push<List<Receipt>>(
      context,
      MaterialPageRoute(
        builder: (_) => ReceiptReviewScreen(
          imagePaths: validPaths,
          expense: widget.expense,
        ),
      ),
    );

    if (!mounted) return;
    if (result != null && result.isNotEmpty) {
      for (final r in result) {
        final savedPath = await ReceiptFileService.copyToAppDir(r.imagePath);
        final receiptToSave = Receipt(
          expenseId: r.expenseId,
          imagePath: savedPath,
          note: r.note,
          createdAt: r.createdAt,
          extractedAmount: r.extractedAmount,
        );
                await _repo.addReceipt(receiptToSave);
      }
            await _loadReceipts();
      await ReceiptNotificationService.instance.showReceiptSaved(
        receiptCount: result.length,
        expenseId: widget.expense.id,
        merchantName: widget.expense.merchant,
      );
      if (!mounted) return;
      _showMessage('${result.length} struk berhasil dilampirkan!');
    }
  }

  Future<void> _editReceipt(Receipt r) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ReceiptEditScreen(receipt: r)),
    );
    if (!mounted) return;
    if (saved == true) {
      await _loadReceipts(); 
      if (!mounted) return;
      _showMessage('Struk berhasil diperbarui');
    }
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.expense;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library),
            tooltip: 'Galeri Struk',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ReceiptGalleryScreen()),
              );
              if (!mounted) return;
              _loadReceipts(); 
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.merchant,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(e.amountText,
                      style: const TextStyle(
                          fontSize: 28, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  _infoRow('Kategori', e.category),
                  _infoRow('Tanggal', e.date),
                  _infoRow('Metode Bayar', e.paymentMethod),
                  _infoRow('Catatan', e.notes.isEmpty ? '-' : e.notes),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _attachFromGallery,
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Lampirkan Struk'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _attachFromCamera,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Ambil Foto'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Text('Bukti Struk (${_receipts.length}/$_maxReceipts)',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_receipts.isEmpty)
            const Text('Belum ada lampiran',
                style: TextStyle(color: Colors.grey))
          else
            ..._receipts.map((r) => Card(
                  child: ListTile(
                    leading: Image.file(File(r.imagePath),
                        width: 56, height: 56, fit: BoxFit.cover),
                    title: Text(r.note.isEmpty ? 'Tanpa catatan' : r.note),
                    subtitle: Text(
                        'Dilampirkan ${r.createdAt.day}/${r.createdAt.month}/${r.createdAt.year}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit),
                      tooltip: 'Edit struk',
                      onPressed: () => _editReceipt(r),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}