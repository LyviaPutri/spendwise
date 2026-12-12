import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import '../../data/repositories/transaction_repository.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';

enum TransactionUiState {
  loading,
  error,
  empty,
  data,
}

class TransactionViewModel extends ChangeNotifier {
  final TransactionRepository _repository;

  TransactionViewModel({TransactionRepository? repository})
      : _repository = repository ?? TransactionRepository();

  TransactionUiState _state = TransactionUiState.loading;
  TransactionUiState get state => _state;

  List<ExpenseModel> _expenses = [];
  List<ExpenseModel> get expenses => List.unmodifiable(_expenses);

  List<CategoryModel> _categories = [];
  List<CategoryModel> get categories => List.unmodifiable(_categories);

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  Future<void> loadInitialData() async {
    _state = TransactionUiState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      try {
        await _repository.syncPendingExpenses();
      } catch (syncError, syncStackTrace) {
        if (kDebugMode) {
          developer.log(
            'Sinkronisasi pengeluaran tertunda gagal/offline: $syncError',
            name: 'TransactionViewModel',
            error: syncError,
            stackTrace: syncStackTrace,
          );
        }
      }

      final results = await Future.wait([
        _repository.getCategories(),
        _repository.getExpenses(),
      ]);
      _categories = results[0] as List<CategoryModel>;
      _expenses = results[1] as List<ExpenseModel>;
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memuat data transaksi: $e',
          name: 'TransactionViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Gagal memuat data pengeluaran.';
      _state = TransactionUiState.error;
    }

    notifyListeners();
  }

  Future<bool> addExpense(ExpenseModel expense) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final saved = await _repository.saveExpense(expense);
      if (!saved) {
        _errorMessage = 'Pengeluaran gagal disimpan ke database lokal.';
        _isSubmitting = false;
        notifyListeners();
        return false;
      }

      _expenses = await _repository.getExpenses();
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menyimpan pengeluaran: $e',
          name: 'TransactionViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Terjadi kesalahan saat menyimpan pengeluaran.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateExpense(ExpenseModel expense) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _repository.updateExpense(expense);
      if (!updated) {
        _errorMessage = 'Pengeluaran gagal diperbarui di database lokal.';
        _isSubmitting = false;
        notifyListeners();
        return false;
      }

      _expenses = await _repository.getExpenses();
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui pengeluaran: $e',
          name: 'TransactionViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Terjadi kesalahan saat memperbarui pengeluaran.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> removeExpense(int id) async {
    try {
      await _repository.deleteExpense(id);
      _expenses = await _repository.getExpenses();
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
      _errorMessage = null;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menghapus pengeluaran: $e',
          name: 'TransactionViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
      _errorMessage = 'Gagal menghapus pengeluaran.';
      _state = TransactionUiState.error;
    }
    notifyListeners();
  }
}