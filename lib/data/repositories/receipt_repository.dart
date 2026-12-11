import 'package:spendwise/data/services/database_helper.dart';
import 'package:spendwise/domain/models/receipt_model.dart';

/// Pintu tunggal untuk data struk (tabel receipt_images).
/// Layar memanggil class ini, bukan DatabaseHelper langsung.
class ReceiptRepository {
  final DatabaseHelper _db = DatabaseHelper.instance;

  // CREATE (FR-10)
  Future<int> addReceipt(Receipt receipt) => _db.insertReceipt(receipt);

  // READ: struk milik satu transaksi
  Future<List<Receipt>> getByExpense(int expenseId) =>
      _db.getReceiptsByExpense(expenseId);

  // READ: semua struk untuk galeri (FR-11)
  Future<List<Receipt>> getAll() => _db.getAllReceipts();

  // UPDATE: ganti foto + catatan (FR-12)
  Future<int> updateReceipt(int id, String filePath, String note) =>
      _db.updateReceipt(id, filePath, note);

  // UPDATE: ganti foto saja (FR-12)
  Future<int> updateReceiptPath(int id, String newPath) =>
      _db.updateReceiptPath(id, newPath);

  // DELETE (FR-13)
  Future<int> deleteReceipt(int id) => _db.deleteReceipt(id);
}