import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:spendwise/data/services/budget_notification_service.dart';

class ReceiptNotificationService {
  ReceiptNotificationService._();

  static final ReceiptNotificationService instance =
      ReceiptNotificationService._();

  static const String receiptChannelId = 'spendwise_receipt_alert';
  static const String receiptChannelName = 'Receipt Saved Alert';
  static const String receiptChannelDescription =
      'Notifikasi saat foto struk berhasil disimpan.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> ensureInitialized() async {
    if (_isInitialized) return;
    _isInitialized = true;

    const InitializationSettings initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payloadStr = response.payload;
        if (payloadStr == null || payloadStr.trim().isEmpty) return;
        try {
          final dynamic decoded = json.decode(payloadStr);
          if (decoded is Map<String, dynamic> &&
              decoded['type'] == 'budget_alert') {
            BudgetNotificationService.instance
                .handleBudgetNotificationTap(decoded);
          }
        } catch (e, stackTrace) {
          if (kDebugMode) {
            developer.log(
              'Gagal mem-parsing payload notifikasi: $e',
              name: 'ReceiptNotificationService',
              error: e,
              stackTrace: stackTrace,
            );
          }
        }
      },
    );

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          receiptChannelId,
          receiptChannelName,
          description: receiptChannelDescription,
          importance: Importance.defaultImportance,
        ),
      );
      await androidPlugin.requestNotificationsPermission();
    }
  }

  Future<void> showReceiptSaved({
    required int receiptCount,
    int? expenseId,
    String? merchantName,
  }) async {
    try {
      await ensureInitialized();

      final String title = 'Struk berhasil disimpan';
      final bool hasMerchant =
          merchantName != null && merchantName.trim().isNotEmpty;
      final String body = hasMerchant
          ? '$receiptCount foto struk untuk ${merchantName.trim()} sudah tersimpan.'
          : '$receiptCount foto struk sudah tersimpan.';

      final Map<String, dynamic> payload = <String, dynamic>{
        'type': 'receipt_gallery',
        'itemId': (expenseId ?? 0).toString(),
      };

      final int notificationId =
          200000 + (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 100000;

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        receiptChannelId,
        receiptChannelName,
        channelDescription: receiptChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        ticker: 'SpendWise Receipt Saved',
      );
      const NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      await _plugin.show(
        notificationId,
        title,
        body,
        details,
        payload: json.encode(payload),
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menampilkan notifikasi struk: $e',
          name: 'ReceiptNotificationService',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }
}