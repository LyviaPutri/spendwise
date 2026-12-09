import 'dart:io';
import 'package:flutter/material.dart';

// LAYAR TIRUAN (alat tes) untuk AddExpenseScreen milik Febiola.
// Nama parameternya sama dengan kontrak di Guide, jadi nanti tinggal diganti.
class DummyAddExpenseScreen extends StatefulWidget {
  final double? initialAmount;
  final String? initialMerchant;
  final String? receiptImagePath;
  final String initialSource;

  const DummyAddExpenseScreen({
    super.key,
    this.initialAmount,
    this.initialMerchant,
    this.receiptImagePath,
    this.initialSource = 'manual',
  });

  @override
  State<DummyAddExpenseScreen> createState() => _DummyAddExpenseScreenState();
}

class _DummyAddExpenseScreenState extends State<DummyAddExpenseScreen> {
  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;

  @override
  void initState() {
    super.initState();
    // AUTO-FILL: nilai awal dari hasil scan, tapi tetap bisa diedit pengguna
    _amountController = TextEditingController(
      text: widget.initialAmount == null
          ? ''
          : widget.initialAmount!.toStringAsFixed(0),
    );
    _merchantController =
        TextEditingController(text: widget.initialMerchant ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  void _save() {
    // Tiruan: belum menyimpan ke database. Cuma menandai "sudah disimpan".
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('(Tiruan) Tersimpan: ${_merchantController.text}, '
            'Rp${_amountController.text}, sumber: ${widget.initialSource}'),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Pengeluaran (Tiruan)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.receiptImagePath != null) ...[
            const Text('Mengisi data berdasarkan struk kamera',
                style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            Center(
              child: Image.file(
                File(widget.receiptImagePath!),
                height: 160,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 16),
          ],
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
              labelText: 'Merchant / Catatan',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _save, child: const Text('Simpan')),
        ],
      ),
    );
  }
}