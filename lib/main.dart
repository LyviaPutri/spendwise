import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'app.dart';
import 'data/services/fcm_service.dart';
import 'firebase_options.dart';
import 'services/notification_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await fcmService.init();
  await fcmService.scheduleDailyReminder(hour: 20, minute: 0);

  NotificationHandler.startListening();

  runApp(const SpendWiseApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    fcmService.handleInitialMessage();
  });
}