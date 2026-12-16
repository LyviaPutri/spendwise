import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:spendwise/config/app_config.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/receipt_model.dart';

class ReceiptRepository {
  final DbHelper _db = DbHelper.instance;

  Uri get _syncEndpoint =>
      Uri.parse('${AppConfig.apiBaseUrl}/receipts/sync.php');

  Future<int> addReceipt(Receipt receipt) async {
    final int localId = await _db.insertReceipt(receipt);
    unawaited(
      _pushToServer(<String, dynamic>{
        ...receipt.toJson(),
        'action': 'insert',
        'id': localId,
      }),
    );
    return localId;
  }

  Future<List<Receipt>> getByExpense(int expenseId) =>
      _db.getReceiptsByExpense(expenseId);

  Future<List<Receipt>> getAll() => _db.getAllReceipts();

  Future<int> updateReceipt(int id, String filePath, String note) async {
    final int affected = await _db.updateReceipt(id, filePath, note);
    if (affected > 0) {
      unawaited(
        _pushToServer(<String, dynamic>{
          'action': 'update',
          'id': id,
          'file_path': filePath,
          'note': note,
        }),
      );
    }
    return affected;
  }

  Future<int> updateReceiptPath(int id, String newPath) async {
    final int affected = await _db.updateReceiptPath(id, newPath);
    if (affected > 0) {
      final List<Receipt> all = await _db.getAllReceipts();
      final Receipt? current = all.where((r) => r.id == id).isNotEmpty
          ? all.firstWhere((r) => r.id == id)
          : null;
      unawaited(
        _pushToServer(<String, dynamic>{
          'action': 'update',
          'id': id,
          'file_path': newPath,
          'note': current?.note ?? '',
        }),
      );
    }
    return affected;
  }

  Future<int> deleteReceipt(int id) async {
    final int affected = await _db.deleteReceipt(id);
    if (affected > 0) {
      unawaited(
        _pushToServer(<String, dynamic>{
          'action': 'delete',
          'id': id,
        }),
      );
    }
    return affected;
  }

  Future<void> _pushToServer(Map<String, dynamic> payload) async {
    final http.Client client = http.Client();
    try {
      final http.Response response = await client
          .post(
            _syncEndpoint,
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=UTF-8',
              'Accept': 'application/json',
            },
            body: json.encode(payload),
          )
          .timeout(AppConfig.requestTimeout);

      if (response.statusCode != 200 && kDebugMode) {
        developer.log(
          'Server merespons status ${response.statusCode} saat sync receipt',
          name: 'ReceiptRepository',
        );
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Sinkronisasi receipt ke server tertunda: $e',
          name: 'ReceiptRepository',
          error: e,
          stackTrace: stackTrace,
        );
      }
    } finally {
      client.close();
    }
  }
}
