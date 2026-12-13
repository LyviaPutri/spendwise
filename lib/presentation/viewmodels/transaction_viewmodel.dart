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
  bool _disposed = false;
  bool _isBackgroundSyncRunning = false;

  Future<void> loadInitialData() async {
    _state = TransactionUiState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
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

    if (!_disposed) {
      notifyListeners();
      _syncInBackground();
    }
  }

  Future<void> _syncInBackground() async {
    if (_isBackgroundSyncRunning || _isSubmitting || _disposed) return;
    _isBackgroundSyncRunning = true;

    try {
      final count = await _repository.syncPendingExpenses();
      if (count > 0 && !_disposed) {
        _expenses = await _repository.getExpenses();
        _state = _expenses.isEmpty
            ? TransactionUiState.empty
            : TransactionUiState.data;
        if (!_disposed) notifyListeners();
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Sinkronisasi latar belakang gagal: $e',
          name: 'TransactionViewModel',
          error: e,
          stackTrace: stackTrace,
        );
      }
    } finally {
      _isBackgroundSyncRunning = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<bool> addExpense(ExpenseModel expense) async {
    final id = await addExpenseWithId(expense);
    return id != null;
  }

  Future<int?> addExpenseWithId(ExpenseModel expense) async {
    if (_isSubmitting) return null;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final id = await _repository.saveExpenseWithId(expense);
      if (id == null) {
        _errorMessage = 'Pengeluaran gagal disimpan ke database lokal.';
        _isSubmitting = false;
        if (!_disposed) notifyListeners();
        return null;
      }

      _expenses = await _repository.getExpenses();
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
      _isSubmitting = false;
      if (!_disposed) notifyListeners();
      return id;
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
      if (!_disposed) notifyListeners();
      return null;
    }
  }

  Future<bool> updateExpense(ExpenseModel expense) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _repository.updateExpense(expense);
      if (!updated) {
        _errorMessage = 'Pengeluaran gagal diperbarui di database lokal.';
        _isSubmitting = false;
        if (!_disposed) notifyListeners();
        return false;
      }

      _expenses = await _repository.getExpenses();
      _state = _expenses.isEmpty
          ? TransactionUiState.empty
          : TransactionUiState.data;
      _isSubmitting = false;
      if (!_disposed) notifyListeners();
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
      if (!_disposed) notifyListeners();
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
    if (!_disposed) notifyListeners();
  }
}