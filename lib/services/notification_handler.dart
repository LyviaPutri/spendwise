import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import '../data/repositories/transaction_repository.dart';

class NotificationHandler {
  static const MethodChannel _channel = MethodChannel('spendwise/notifikasi');

  static String _lastNotificationText = '';
  static DateTime? _lastNotificationTime;

  static void startListening() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'notifikasiMasuk') {
        final String info = call.arguments.toString();

        final List<String> lines = info.split('\n');
        if (lines.length >= 3) {
          final String pack = lines[0].replaceFirst('Dari: ', '').trim();
          final String title = lines[1].replaceFirst('Judul: ', '').trim();
          final String text = lines.length > 3
              ? lines.sublist(2).join('\n').replaceFirst('Isi: ', '').trim()
              : lines[2].replaceFirst('Isi: ', '').trim();

          if (kDebugMode) {
            developer.log(
              'Notifikasi masuk dari $pack | judul: $title',
              name: 'spendwise.gopay_handler',
            );
          }

          final DateTime now = DateTime.now();
          if (text == _lastNotificationText && _lastNotificationTime != null) {
            if (now.difference(_lastNotificationTime!).inSeconds < 5) {
              if (kDebugMode) {
                developer.log(
                  'Mencegah duplikat: Notifikasi yang sama baru saja diproses.',
                  name: 'spendwise.gopay_handler',
                );
              }
              return;
            }
          }

          if (pack == 'com.gojek.app' || pack == 'com.gojek.gopay') {
            final RegExp nominalRegex = RegExp(r'Rp\s?([\d.,]+)');
            final Match? nominalMatch = nominalRegex.firstMatch(text);

            if (nominalMatch != null) {
              _lastNotificationText = text;
              _lastNotificationTime = now;

              String rawNominal = nominalMatch.group(1)!.trim();
              if (rawNominal.contains(',') && rawNominal.contains('.')) {
                rawNominal = rawNominal.replaceAll('.', '').replaceAll(',', '.');
              } else if (rawNominal.contains(',')) {
                final parts = rawNominal.split(',');
                if (parts.last.length == 2) {
                  rawNominal =
                      '${parts.first.replaceAll('.', '')}.${parts.last}';
                } else {
                  rawNominal = rawNominal.replaceAll(',', '');
                }
              } else {
                rawNominal = rawNominal.replaceAll('.', '');
              }

              final double amount = double.tryParse(rawNominal) ?? 0.0;
              if (amount <= 0) {
                if (kDebugMode) {
                  developer.log(
                    'Nominal tidak valid ($rawNominal) pada notifikasi Gojek ini.',
                    name: 'spendwise.gopay_handler',
                  );
                }
                return;
              }

              String merchantName = 'GoPay Merchant';

              final RegExp merchantRegexPay = RegExp(r'ke\s(.*?)\ssebesar');
              final Match? matchPay = merchantRegexPay.firstMatch(text);

              final RegExp merchantRegexTransfer = RegExp(r'ke\s([^.\n]+)');
              final Match? matchTransfer = merchantRegexTransfer.firstMatch(text);

              if (matchPay != null) {
                merchantName = matchPay.group(1)!.trim();
              } else if (matchTransfer != null) {
                merchantName = matchTransfer.group(1)!.trim();
              }

              if (kDebugMode) {
                developer.log(
                  'Nominal Extracted: $amount | Merchant/Penerima: $merchantName',
                  name: 'spendwise.gopay_handler',
                );
              }

              final newExpense = ExpenseModel(
                categoryId: 5,
                amount: amount,
                expenseDate: DateTime.now().toIso8601String(),
                notes: 'Otomatis dari GoPay',
                merchantName: merchantName,
                paymentMethod: 'Non-Tunai',
                source: 'gopay',
              );

              try {
                final repository = TransactionRepository();
                final bool isSynced = await repository.saveExpense(newExpense);
                if (kDebugMode) {
                  if (isSynced) {
                    developer.log(
                      'Berhasil disimpan ke SQLite Lokal dan dijadwalkan sinkronisasi ke Server',
                      name: 'spendwise.gopay_handler',
                    );
                  } else {
                    developer.log(
                      'Gagal menyimpan ke SQLite Lokal',
                      name: 'spendwise.gopay_handler',
                    );
                  }
                }
              } catch (e) {
                if (kDebugMode) {
                  developer.log(
                    'Gagal memproses data notifikasi: $e',
                    name: 'spendwise.gopay_handler',
                  );
                }
              }
            } else {
              if (kDebugMode) {
                developer.log(
                  'Nominal tidak ditemukan dalam notifikasi Gojek ini.',
                  name: 'spendwise.gopay_handler',
                );
              }
            }
          }
        }
      }
    });
  }

  static Future<bool> checkPermission() async {
    final bool isGranted = await _channel.invokeMethod('cekIzin');
    return isGranted;
  }

  static Future<void> openSettings() async {
    await _channel.invokeMethod('bukaPengaturan');
  }
}