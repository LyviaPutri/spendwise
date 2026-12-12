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
}