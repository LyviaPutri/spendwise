import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../data/repositories/receipt_repository.dart';
import 'package:spendwise/domain/models/receipt_model.dart';
import '../../../data/services/receipt_file_service.dart';
import '../../../data/services/receipt_validator.dart';

class ReceiptEditScreen extends StatefulWidget {
  final Receipt receipt;

  const ReceiptEditScreen({super.key, required this.receipt});

  @override
  State<ReceiptEditScreen> createState() => _ReceiptEditScreenState();
}

class _ReceiptEditScreenState extends State<ReceiptEditScreen> {
  late final TextEditingController _noteController;
  String? _newPhotoPath;
  bool _isSaving = false;
  final ImagePicker _picker = ImagePicker();
  final ReceiptRepository _repo = ReceiptRepository();

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.receipt.note);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  Future<void> _pickNewPhoto() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final check = await ReceiptValidator.filterValid([picked]);
    if (!mounted) return;
    if (check.validPaths.isEmpty) {
      _showMessage('Foto ditolak (harus JPG/PNG, maks 5 MB)', isError: true);
      return;
    }
    setState(() => _newPhotoPath = check.validPaths.first);
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);

    final oldPath = widget.receipt.imagePath;
    String finalPath = oldPath;

    if (_newPhotoPath != null) {
      finalPath = await ReceiptFileService.copyToAppDir(_newPhotoPath!);
    }

    await _repo.updateReceipt(
      widget.receipt.id!,
      finalPath,
      _noteController.text.trim(),
    );

    if (_newPhotoPath != null) {
      try {
        final oldFile = File(oldPath);
        if (await oldFile.exists()) await oldFile.delete();
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final shownPath = _newPhotoPath ?? widget.receipt.imagePath;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Struk')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _newPhotoPath == null ? 'Foto struk' : 'Foto baru',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Image.file(
                            File(shownPath),
                            height: 220,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stack) =>
                                const Icon(Icons.broken_image,
                                    size: 80, color: Colors.grey),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton.icon(
                            onPressed: _isSaving ? null : _pickNewPhoto,
                            icon: const Icon(Icons.swap_horiz),
                            label: const Text('Ganti foto'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _noteController,
                          maxLength: 100,
                          decoration: const InputDecoration(
                            labelText: 'Catatan foto (opsional)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
