import 'package:flutter/material.dart';
import 'data/services/fcm_routing_service.dart';
import 'modules/expense/screens/add_expense_screen.dart';
import 'modules/expense/screens/expense_list_screen.dart';
import 'modules/expense/screens/main_navigation.dart';
import 'services/local_notification_service.dart';
import 'services/notification_handler.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Alarm harian diaktifkan
  await LocalNotificationService.initialize();
  await LocalNotificationService.scheduleDailyNotification();

  // 2. Aktifkan pendengar notifikasi GoPay
  NotificationHandler.startListening();

  runApp(const SpendWiseApp());
}

class SpendWiseApp extends StatelessWidget {
  const SpendWiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpendWise',
      debugShowCheckedModeBanner: false,
      navigatorKey: FcmRoutingService.navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      home: const MainNavigation(),
      routes: {
        '/add-expense': (context) => const AddExpenseScreen(),
        '/expenses': (context) => const ExpenseListScreen(),
      },
    );
  }
}