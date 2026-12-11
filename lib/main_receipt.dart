import 'package:flutter/material.dart';
import 'package:spendwise/ui/receipts/widgets/dummy_expense.dart';
import 'package:spendwise/ui/receipts/widgets/expense_detail_screen.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: ExpenseDetailScreen(
      // Data dummy: nanti diganti data dari modul pengeluaran
      expense: Expense(
        id: 1,
        merchant: 'Indomaret',
        amount: 25000,
        category: 'Belanja',
        date: '5 Okt 2026',
        notes: 'Beli snack dan minum',
        paymentMethod: 'Tunai',
      ),
    ),
  ));
}