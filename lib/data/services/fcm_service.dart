import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:spendwise/ui/receipts/widgets/savings_alert_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../app.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    developer.log(
      'Pesan background diterima: ${message.messageId} | data: ${message.data}',
      name: 'FcmService',
    );
  }
}

class FcmService {
  FcmService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  StreamSubscription<String>? _registrationSubscription;
  bool _localInitialized = false;

  Future<void> init() async {
    await _initLocalNotifications();
    await _requestPermission();
    _listenRegistration();
    await _messaging.register();
    _listenMessages();
  }

  Future<void> _initLocalNotifications() async {
    if (_localInitialized) return;

    const androidSettings =
        AndroidInitializationSettings('@drawable/ic_stat_spendwise');
    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _handleLocalNotificationPayload(response.payload);
      },
    );

    _localInitialized = true;
  }

  void _handleLocalNotificationPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;

    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        if (decoded['type'] == 'savings_alert') {
          showSavingsFromPayload(decoded);
          return;
        }
        _navigateToDetail(
          type: decoded['type']?.toString() ?? 'daily_reminder',
          itemId: decoded['itemId']?.toString() ?? '-',
        );
      }
    } catch (_) {
      _navigateToDetail(type: 'daily_reminder', itemId: '-');
    }
  }

  Future<void> scheduleDailyReminder({
    int hour = 20,
    int minute = 0,
  }) async {
    await _initLocalNotifications();

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    const androidDetails = AndroidNotificationDetails(
      'spendwise_daily_reminder',
      'Pengingat Harian',
      channelDescription: 'Pengingat mencatat pengeluaran harian SpendWise',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);

    final payload = jsonEncode({
      'type': 'daily_reminder',
      'itemId': 'today',
    });

    await _localNotifications.cancel(1001);
    await _localNotifications.zonedSchedule(
      1001,
      'Jangan lupa catat pengeluaran hari ini!',
      'Yuk catat pengeluaran harianmu di SpendWise. Ketuk untuk menambah pengeluaran.',
      scheduledDate,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: payload,
    );

    if (kDebugMode) {
      developer.log(
        'Pengingat harian dijadwalkan pada: $scheduledDate',
        name: 'FcmService',
      );
    }
  }

  Future<void> handleInitialMessage() async {
    final NotificationAppLaunchDetails? launchDetails =
        await _localNotifications.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse != null) {
      _handleLocalNotificationPayload(
        launchDetails.notificationResponse!.payload,
      );
      return;
    }

    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    if (kDebugMode) {
      developer.log(
        'Initial message saat terminated: ${initialMessage?.data}',
        name: 'FcmService',
      );
    }
    if (initialMessage != null) {
      _handleMessageTap(initialMessage);
    }
  }

  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;
    if (kDebugMode) {
      developer.log(
        'Status izin notifikasi: ${settings.authorizationStatus}',
        name: 'FcmService',
      );
    }
  }

  void _listenRegistration() {
    _registrationSubscription = _messaging.onRegistered.listen(
      (String id) {
        installationId.value = id;
        if (kDebugMode) {
          developer.log(
            'Firebase Installation ID: $id',
            name: 'FcmService',
          );
        }
      },
      onError: (Object error) {
        if (kDebugMode) {
          developer.log(
            'Gagal registrasi ke FCM: $error',
            name: 'FcmService',
            error: error,
          );
        }
      },
    );
  }

  void _listenMessages() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (kDebugMode) {
        developer.log(
          'Pesan foreground: ${message.messageId} | data: ${message.data}',
          name: 'FcmService',
        );
      }
      _showInAppBanner(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);
  }

  void _showInAppBanner(RemoteMessage message) {
    final overlayContext = navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) return;

    final title = message.notification?.title ?? 'Notifikasi SpendWise';
    final type = message.data['type'];

    ScaffoldMessenger.of(overlayContext).showSnackBar(
      SnackBar(
        content: Text(title),
        duration: const Duration(seconds: 6),
        action: type == null
            ? null
            : SnackBarAction(
                label: 'Lihat',
                onPressed: () => _handleMessageTap(message),
              ),
      ),
    );
  }

  void _handleMessageTap(RemoteMessage message) {
    final String? type = message.data['type'];
    final String? itemId = message.data['itemId'] ?? message.data['id'];

    if (type == 'savings_alert') {
      showSavingsFromPayload(Map<String, dynamic>.from(message.data));
      return;
    }

    if (type == 'detail' ||
        type == 'budget_alert' ||
        type == 'receipt_gallery' ||
        type == 'daily_reminder') {
      _navigateToDetail(
        type: type ?? 'daily_reminder',
        itemId: itemId ?? '-',
      );
      return;
    }

    if (kDebugMode) {
      developer.log(
        'Notifikasi tanpa data navigasi khusus: ${message.data}',
        name: 'FcmService',
      );
    }
  }

  void _navigateToDetail({
    required String type,
    required String itemId,
  }) {
    if (type == 'receipt_gallery') {
      navigatorKey.currentState?.pushNamed(
        SpendWiseApp.receiptGalleryRoute,
        arguments: {'type': type, 'itemId': itemId},
      );
      return;
    }
    navigatorKey.currentState?.pushNamed(
      SpendWiseApp.detailRoute,
      arguments: {'type': type, 'itemId': itemId},
    );
  }

  void dispose() {
    _registrationSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
  }
}