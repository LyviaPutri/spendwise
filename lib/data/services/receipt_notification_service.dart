import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class ReceiptNotificationService {
  ReceiptNotificationService._();

  static final ReceiptNotificationService instance =
      ReceiptNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> showReceiptSaved({
    int count = 1,
    int? receiptCount,
    int? expenseId,
    String? merchantName,
  }) async {
    final total = receiptCount ?? count;

    const androidDetails = AndroidNotificationDetails(
      'spendwise_receipt_alert',
      'Receipt Saved Alert',
      channelDescription: 'Pemberitahuan saat foto struk berhasil disimpan',
      importance: Importance.high,
      priority: Priority.high,
    );

    final payload = jsonEncode({
      'type': 'receipt_gallery',
      'itemId': '-',
    });

    final tujuan = (merchantName == null || merchantName.isEmpty)
        ? ''
        : ' untuk $merchantName';

    try {
      await _plugin.show(
        2001,
        'Struk berhasil disimpan',
        total == 1
            ? '1 foto struk$tujuan sudah tersimpan. Ketuk untuk melihat galeri.'
            : '$total foto struk$tujuan sudah tersimpan. Ketuk untuk melihat galeri.',
        const NotificationDetails(android: androidDetails),
        payload: payload,
      );
    } catch (e) {
      debugPrint('Receipt Saved Alert gagal: $e');
    }
  }
}