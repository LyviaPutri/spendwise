import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/receipt_model.dart';

class ReceiptRepository {
    final DbHelper _db = DbHelper.instance;

  Future<int> addReceipt(Receipt receipt) => _db.insertReceipt(receipt);

  Future<List<Receipt>> getByExpense(int expenseId) =>
      _db.getReceiptsByExpense(expenseId);

  Future<List<Receipt>> getAll() => _db.getAllReceipts();

  Future<int> updateReceipt(int id, String filePath, String note) =>
      _db.updateReceipt(id, filePath, note);

  Future<int> updateReceiptPath(int id, String newPath) =>
      _db.updateReceiptPath(id, newPath);

  Future<int> deleteReceipt(int id) => _db.deleteReceipt(id);
}