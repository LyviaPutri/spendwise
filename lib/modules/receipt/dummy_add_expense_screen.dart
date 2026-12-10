import 'dart:io';
import 'package:flutter/material.dart';

// LAYAR TIRUAN (alat tes). Nama parameternya sama dengan AddExpenseScreen Febi.
class DummyAddExpenseScreen extends StatefulWidget {
  final double? initialAmount;
  final String? initialMerchant;
  final int? initialCategoryId;
  final String? initialPaymentMethod;
  final DateTime? initialDate;
  final String? receiptImagePath;
  final String initialSource;

  const DummyAddExpenseScreen({
    super.key,
    this.initialAmount,
    this.initialMerchant,
    this.initialCategoryId,
    this.initialPaymentMethod,
    this.initialDate,
    this.receiptImagePath,
    this.initialSource = 'manual',
  });

  @override
  State<DummyAddExpenseScreen> createState() => _DummyAddExpenseScreenState();
}

class _DummyAddExpenseScreenState extends State<DummyAddExpenseScreen> {
  static const Map<int, String> _categories = {
    1: 'Makanan',
    2: 'Transport',
    3: 'Belanja',
    4: 'Hiburan',
    5: 'Lainnya',
  };

  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;
  late int _categoryId;
  late String _payment;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    // AUTO-FILL dari hasil scan, semuanya tetap bisa diedit
    _amountController = TextEditingController(
        text: widget.initialAmount?.toStringAsFixed(0) ?? '');
    _merchantController =
        TextEditingController(text: widget.initialMerchant ?? '');
    _categoryId = widget.initialCategoryId ?? 5;
    _payment = widget.initialPaymentMethod ?? 'Tunai';
    _date = widget.initialDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _save() {
    // Tiruan: belum menyimpan ke database
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('(Tiruan) Rp${_amountController.text}, '
            '${_categories[_categoryId]}, $_payment'),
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
            Image.file(File(widget.receiptImagePath!), height: 160),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Nominal (Rp)'),
          ),
          TextField(
            controller: _merchantController,
            decoration: const InputDecoration(labelText: 'Keterangan'),
          ),
          DropdownButtonFormField<int>(
            initialValue: _categoryId,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: _categories.entries
                .map((e) =>
                    DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => _categoryId = v!),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: ['Tunai', 'Non-Tunai']
                .map((m) => ChoiceChip(
                      label: Text(m),
                      selected: _payment == m,
                      onSelected: (_) => setState(() => _payment = m),
                    ))
                .toList(),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tanggal'),
            subtitle: Text('${_date.day}/${_date.month}/${_date.year}'),
            trailing: const Icon(Icons.calendar_today),
            onTap: _pickDate,
          ),
          ElevatedButton(onPressed: _save, child: const Text('Simpan')),
        ],
      ),
    );
  }
}