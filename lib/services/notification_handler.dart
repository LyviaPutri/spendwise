import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../data/repositories/transaction_repository.dart';
import 'package:spendwise/domain/models/expense_model.dart';

class NotificationHandler {
  static const MethodChannel _channel = MethodChannel('spendwise/notifikasi');

  // Variabel untuk menyimpan histori notifikasi terakhir (Anti-Duplikat)
  static String _lastNotificationText = "";
  static DateTime? _lastNotificationTime;

  static void startListening() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == "notifikasiMasuk") {
        final String info = call.arguments.toString();

        final List<String> lines = info.split('\n');
        if (lines.length >= 3) {
          final String pack = lines[0].replaceFirst('Dari: ', '').trim();
          final String title = lines[1].replaceFirst('Judul: ', '').trim();
          final String text = lines[2].replaceFirst('Isi: ', '').trim();

          if (kDebugMode) {
            developer.log(
              'Notifikasi masuk dari $pack | judul: $title',
              name: 'spendwise.gopay_handler',
            );
          }

          // Pengecekan Anti-Duplikat (Mencegah input ganda dalam jeda 5 detik)
          final DateTime now = DateTime.now();
          if (text == _lastNotificationText && _lastNotificationTime != null) {
            if (now.difference(_lastNotificationTime!).inSeconds < 5) {
              if (kDebugMode) {
                developer.log(
                  'Mencegah duplikat: Notifikasi yang sama baru saja diproses.',
                  name: 'spendwise.gopay_handler',
                );
              }
              return; // Hentikan eksekusi di sini agar tidak tersimpan ganda
            }
          }

          if (pack == 'com.gojek.app' || pack == 'com.gojek.gopay') {
            // 1. PERBAIKAN REGEX NOMINAL: Menangkap angka berapa pun (besar/kecil) di belakang Rp
            final RegExp nominalRegex = RegExp(r'Rp\s?([\d\.]+)');
            final Match? nominalMatch = nominalRegex.firstMatch(text);

            if (nominalMatch != null) {
              _lastNotificationText = text;
              _lastNotificationTime = now;

              // Membersihkan titik pemisah ribuan agar bisa di-parse menjadi double
              final String nominalString =
                  nominalMatch.group(1)!.replaceAll('.', '');
              final double amount = double.tryParse(nominalString) ?? 0.0;

              // 2. PERBAIKAN REGEX MERCHANT/PENERIMA
              String merchantName = "GoPay Merchant";

              // Skenario A: Untuk transaksi belanja / pembayaran (biasanya pakai "ke X sebesar")
              final RegExp merchantRegexPay = RegExp(r'ke\s(.*?)\ssebesar');
              final Match? matchPay = merchantRegexPay.firstMatch(text);

              // Skenario B: Untuk transfer antar teman (P2P) ("transfer RpX ke [Nama].")
              final RegExp merchantRegexTransfer = RegExp(r'ke\s([^.]+)');
              final Match? matchTransfer = merchantRegexTransfer.firstMatch(text);

              // Cek skenario A dulu, kalau gagal, pakai skenario B
              if (matchPay != null) {
                merchantName = matchPay.group(1)!.trim();
              } else if (matchTransfer != null) {
                merchantName = matchTransfer.group(1)!.trim();
                // Opsional: Hapus kata "Lyvia Putri Lestari" agar murni nama saja kalau ada sisa teks aneh
              }

              if (kDebugMode) {
                developer.log(
                  'Nominal Extracted: $amount | Merchant/Penerima: $merchantName',
                  name: 'spendwise.gopay_handler',
                );
              }

              // Menyimpan data
              final newExpense = ExpenseModel(
                categoryId: 5, // Lainnya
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
                      'Berhasil disimpan ke SQLite Lokal dan disinkronisasi ke Server',
                      name: 'spendwise.gopay_handler',
                    );
                  } else {
                    developer.log(
                      'Berhasil disimpan ke SQLite Lokal; sinkronisasi server tertunda (cek IP/Koneksi)',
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