import 'package:flutter/material.dart';
import 'package:spendwise/modules/expense/screens/add_expense_screen.dart';
import 'package:spendwise/modules/expense/screens/main_navigation.dart';
import 'package:spendwise/services/notification_handler.dart';
import 'package:spendwise/ui/receipts/widgets/receipt_gallery_screen.dart';
import 'data/services/fcm_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final FcmService fcmService = FcmService(navigatorKey);

class SpendWiseApp extends StatefulWidget {
  const SpendWiseApp({super.key});

  static const String homeRoute = '/';
  static const String detailRoute = '/detail';
  static const String receiptGalleryRoute = '/receipts';

  @override
  State<SpendWiseApp> createState() => _SpendWiseAppState();
}

class _SpendWiseAppState extends State<SpendWiseApp> {
  @override
  void initState() {
    super.initState();
    NotificationHandler.startListening();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fcmService.checkAndTriggerDailyReminder();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpendWise',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      initialRoute: SpendWiseApp.homeRoute,
      onGenerateRoute: (RouteSettings settings) {
        switch (settings.name) {
          case SpendWiseApp.homeRoute:
            return MaterialPageRoute<void>(
              builder: (_) => const MainNavigation(),
              settings: settings,
            );
          case SpendWiseApp.receiptGalleryRoute:
            return MaterialPageRoute<void>(
              builder: (_) => const ReceiptGalleryScreen(),
              settings: settings,
            );
          case SpendWiseApp.detailRoute:
            return MaterialPageRoute<void>(
              builder: (_) => const AddExpenseScreen(),
              settings: settings,
            );
          default:
            return null;
        }
      },
      onUnknownRoute: (RouteSettings settings) {
        return MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Halaman Tidak Ditemukan')),
            body: Center(
              child: Text('Route "${settings.name}" tidak terdaftar.'),
            ),
          ),
          settings: settings,
        );
      },
    );
  }
}