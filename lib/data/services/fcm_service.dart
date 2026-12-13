import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../app.dart';
import 'api_client.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background diterima: ${message.messageId}');
  debugPrint('Data: ${message.data}');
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
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;

        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            _navigateToDetail(
              type: decoded['type']?.toString() ?? 'daily_reminder',
              itemId: decoded['itemId']?.toString() ?? '-',
            );
          }
        } catch (_) {
          _navigateToDetail(type: 'daily_reminder', itemId: '-');
        }
      },
    );

    _localInitialized = true;
  }

  Future<void> checkAndTriggerDailyReminder() async {
    final shouldSend = await _apiClient.shouldSendDailyReminder();
    debugPrint('Hasil cek pengingat harian (shouldSend): $shouldSend');
    if (!shouldSend) return;

    await showDailyReminderNotification();
  }

  Future<void> showDailyReminderNotification() async {
    await _initLocalNotifications();

    const androidDetails = AndroidNotificationDetails(
      'daily_reminder_channel',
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

    await _localNotifications.show(
      1001,
      'Jangan lupa catat pengeluaran hari ini!',
      'Belum ada pengeluaran tercatat hari ini. Ketuk untuk menambah pengeluaran.',
      details,
      payload: payload,
    );
  }

  Future<void> handleInitialMessage() async {
    final RemoteMessage? initialMessage = await _messaging.getInitialMessage();
    debugPrint('Initial message saat terminated: ${initialMessage?.data}');
    if (initialMessage != null) {
      _handleMessageTap(initialMessage);
    }
  }

  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission();
    authorizationStatus.value = settings.authorizationStatus;
    debugPrint('Status izin: ${settings.authorizationStatus}');
  }

  void _listenRegistration() {
    _registrationSubscription = _messaging.onRegistered.listen(
      (String id) {
        installationId.value = id;
        debugPrint('Firebase Installation ID: $id');
      },
      onError: (Object error) {
        debugPrint('Gagal registrasi ke FCM: $error');
      },
    );
  }

  void _listenMessages() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('Pesan foreground: ${message.messageId}');
      debugPrint('Data pesan: ${message.data}');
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

    debugPrint('Notifikasi tanpa data navigasi khusus: ${message.data}');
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