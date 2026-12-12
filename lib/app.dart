import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/modules/expense/screens/main_navigation.dart';
import 'package:spendwise/services/notification_handler.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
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
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<DbHelper>.value(value: DbHelper.instance),
        Provider<BudgetRepository>(
          create: (BuildContext context) => BudgetRepositoryImpl(
            dbHelper: context.read<DbHelper>(),
          ),
        ),
        ChangeNotifierProvider<BudgetViewModel>(
          create: (BuildContext context) => BudgetViewModel(
            repository: context.read<BudgetRepository>(),
            calculateUsageUseCase: const CalculateBudgetUsageUseCase(),
          )..loadBudgets(),
        ),
      ],
      child: MaterialApp(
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
              final args = settings.arguments as Map<String, dynamic>?;
              return MaterialPageRoute<void>(
                builder: (_) => _NotificationDetailScreen(
                  type: args?['type']?.toString() ?? '-',
                  itemId: args?['itemId']?.toString() ?? '-',
                ),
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
      ),
    );
  }
}

class _NotificationDetailScreen extends StatelessWidget {
  const _NotificationDetailScreen({
    required this.type,
    required this.itemId,
  });

  final String type;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Notifikasi')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tipe: $type',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('Item ID: $itemId',
                  style: Theme.of(context).textTheme.headlineSmall),
            ],
          ),
        ),
      ),
    );
  }
}