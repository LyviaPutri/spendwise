import 'dart:io';
import 'package:flutter/material.dart';
import 'package:spendwise/ui/receipts/widgets/dummy_expense.dart';
import 'package:spendwise/domain/models/receipt_model.dart';

class ReceiptReviewScreen extends StatefulWidget {
  final List<String> imagePaths;
  final Expense expense;

  const ReceiptReviewScreen({
    super.key,
    required this.imagePaths,
    required this.expense,
  });

  @override
  State<ReceiptReviewScreen> createState() => _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends State<ReceiptReviewScreen> {
  late final List<TextEditingController> _noteControllers;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _noteControllers = List.generate(
      widget.imagePaths.length,
      (_) => TextEditingController(),
    );
  }

  @override
  void dispose() {
    for (final c in _noteControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;

    final now = DateTime.now();

    final receipts = List.generate(widget.imagePaths.length, (i) {
      return Receipt(
        expenseId: widget.expense.id,
        imagePath: widget.imagePaths[i],
        note: _noteControllers[i].text.trim(),
        createdAt: now,
      );
    });

    Navigator.pop(context, receipts);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review Lampiran')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dilampirkan ke: ${widget.expense.merchant} '
                '(${widget.expense.amountText})'),
            const SizedBox(height: 4),
            Text('${widget.imagePaths.length} foto dipilih',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),

            Expanded(
              child: ListView.builder(
                itemCount: widget.imagePaths.length,
                itemBuilder: (context, i) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Foto ${i + 1}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Center(
                            child: Image.file(
                              File(widget.imagePaths[i]),
                              height: 220,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _noteControllers[i],
                            maxLength: 100,
                            decoration: InputDecoration(
                              labelText: 'Catatan foto ${i + 1} (opsional)',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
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
                    : const Text('Lampirkan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
