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
import 'api_client.dart';
import 'budget_notification_service.dart';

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
  FcmService(this.navigatorKey, {ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  final GlobalKey<NavigatorState> navigatorKey;
  final ApiClient _apiClient;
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
        if (decoded['type'] == 'budget_alert') {
          BudgetNotificationService.instance
              .handleBudgetNotificationTap(decoded);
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

    Future<void> checkAndTriggerDailyReminder() async {
    final shouldSend = await _apiClient.shouldSendDailyReminder();
    if (kDebugMode) {
      developer.log(
        'Hasil cek pengingat harian (shouldSend): $shouldSend',
        name: 'FcmService',
      );
    }
    if (!shouldSend) return;

    await scheduleDailyReminder();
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
    final String title = message.notification?.title ?? 'Peringatan SpendWise';
    final String body = message.notification?.body ?? '';
    final String type = message.data['type']?.toString() ?? 'detail';
    final String itemId =
        (message.data['itemId'] ?? message.data['id'] ?? '-').toString();

    _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'spendwise_budget_warning',
          'Peringatan Batas Anggaran',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode({
        'type': type,
        'itemId': itemId,
        ...message.data,
      }),
    );
  }

  void _handleMessageTap(RemoteMessage message) {
    final String? type = message.data['type'];
    final String? itemId = message.data['itemId'] ?? message.data['id'];

    if (type == 'savings_alert') {
      showSavingsFromPayload(Map<String, dynamic>.from(message.data));
      return;
    }

    if (type == 'budget_alert') {
      BudgetNotificationService.instance.handleBudgetNotificationTap(
        Map<String, dynamic>.from(message.data),
      );
      return;
    }

    if (type == 'detail' ||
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

  static String topicForCategory(int categoryId) => 'budget_cat_$categoryId';

  Future<void> syncCategoryBudgetTopics(Iterable<int> activeCategoryIds) async {
    const List<int> allCategoryIds = <int>[1, 2, 3, 4, 5];
    final Set<int> activeSet = activeCategoryIds.toSet();

    for (final int categoryId in allCategoryIds) {
      final String topic = topicForCategory(categoryId);
      try {
        if (activeSet.contains(categoryId)) {
          await _messaging.subscribeToTopic(topic);
          if (kDebugMode) {
            developer.log('Subscribed ke topic: $topic', name: 'FcmService');
          }
        } else {
          await _messaging.unsubscribeFromTopic(topic);
          if (kDebugMode) {
            developer.log('Unsubscribed dari topic: $topic', name: 'FcmService');
          }
        }
      } catch (e) {
        if (kDebugMode) {
          developer.log(
            'Gagal memperbarui subscription topic $topic: $e',
            name: 'FcmService',
          );
        }
      }
    }
  }

  void dispose() {
    _registrationSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
  }
}
