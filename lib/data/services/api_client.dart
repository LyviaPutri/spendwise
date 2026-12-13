import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import 'package:spendwise/domain/models/expense_model.dart';

class ApiClient {
  final String baseUrl;
  final Duration timeout;

  ApiClient({
    String? baseUrl,
    Duration? timeout,
  })  : baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        timeout = timeout ?? AppConfig.requestTimeout;

  Future<bool> syncExpenseToServer(ExpenseModel expense) async {
    final client = http.Client();
    try {
      final int safeCategoryId = expense.categoryId > 0 ? expense.categoryId : 1;
      final String safePaymentMethod =
          (expense.paymentMethod != null && expense.paymentMethod!.trim().isNotEmpty)
              ? expense.paymentMethod!.trim()
              : 'Tunai';

      final response = await client
          .post(
            Uri.parse('$baseUrl/save_expense.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'category_id': safeCategoryId,
              'amount': expense.amount,
              'expense_date': expense.expenseDate,
              'merchant_name': expense.merchantName,
              'payment_method': safePaymentMethod,
              'notes': expense.notes ?? '',
              'source': expense.source,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded['status'] == 'success';
        }
      }
      return false;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal sinkronisasi pengeluaran ke server: $e',
          name: 'ApiClient',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    } finally {
      client.close();
    }
  }

  Future<bool> updateExpenseOnServer(
    ExpenseModel updatedExpense, {
    ExpenseModel? previousExpense,
  }) async {
    final client = http.Client();
    try {
      final int safeCategoryId =
          updatedExpense.categoryId > 0 ? updatedExpense.categoryId : 1;
      final String safePaymentMethod = (updatedExpense.paymentMethod != null &&
              updatedExpense.paymentMethod!.trim().isNotEmpty)
          ? updatedExpense.paymentMethod!.trim()
          : 'Tunai';

      final response = await client
          .post(
            Uri.parse('$baseUrl/update_expense.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'id': updatedExpense.id ?? 0,
              'category_id': safeCategoryId,
              'amount': updatedExpense.amount,
              'expense_date': updatedExpense.expenseDate,
              'merchant_name': updatedExpense.merchantName,
              'payment_method': safePaymentMethod,
              'notes': updatedExpense.notes ?? '',
              'source': updatedExpense.source,
              'old_amount': previousExpense?.amount ?? updatedExpense.amount,
              'old_expense_date':
                  previousExpense?.expenseDate ?? updatedExpense.expenseDate,
              'old_source': previousExpense?.source ?? updatedExpense.source,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded['status'] == 'success';
        }
      }
      return false;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui pengeluaran di server: $e',
          name: 'ApiClient',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    } finally {
      client.close();
    }
  }

  Future<bool> shouldSendDailyReminder() async {
    final client = http.Client();
    try {
      final response = await client
          .get(Uri.parse('$baseUrl/check_daily_reminder.php'))
          .timeout(timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final value = decoded['should_send_reminder'];
          if (value is bool) return value;
          if (value is int) return value == 1;
          if (value is String) {
            return value.toLowerCase() == 'true' || value == '1';
          }
        }
      }
      return false;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal cek pengingat harian ke server: $e',
          name: 'ApiClient',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    } finally {
      client.close();
    }
  }
}