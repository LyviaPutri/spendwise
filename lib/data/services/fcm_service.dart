import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../../app.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background diterima: ${message.messageId}');
  debugPrint('Data: ${message.data}');
}

class FcmService {
  FcmService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  StreamSubscription<String>? _registrationSubscription;

  Future<void> init() async {
    await _requestPermission();
    _listenRegistration();
    await _messaging.register();
    _listenMessages();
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

    if (type == 'detail' || type == 'budget_alert' || type == 'receipt_gallery') {
      navigatorKey.currentState?.pushNamed(
        SpendWiseApp.detailRoute,
        arguments: {'type': type, 'itemId': itemId},
      );
      return;
    }

    debugPrint('Notifikasi tanpa data navigasi khusus: ${message.data}');
  }

  void dispose() {
    _registrationSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
  }
}