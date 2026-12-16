import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/data/repositories/budget_repository.dart';
import 'package:spendwise/data/repositories/budget_repository_impl.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/data/services/permission_service.dart';
import 'package:spendwise/domain/use_cases/calculate_budget_usage_use_case.dart';
import 'package:spendwise/domain/use_cases/check_monthly_savings_use_case.dart';
import 'package:spendwise/modules/expense/screens/add_expense_screen.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fcmService.checkAndTriggerDailyReminder();
      CheckMonthlySavingsUseCase(
        repository: BudgetRepositoryImpl(),
      ).checkOnAppOpen();
      final navContext = navigatorKey.currentContext;
      if (navContext != null) {
        PermissionService.instance.showIntroIfNeeded(navContext);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BudgetRepository>(
          create: (_) => BudgetRepositoryImpl(
            dbHelper: DbHelper.instance,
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
              {
                final args = settings.arguments;
                int? receiptId;
                if (args is Map) {
                  receiptId = int.tryParse(args['itemId']?.toString() ?? '');
                }
                return MaterialPageRoute<void>(
                  builder: (_) => ReceiptGalleryScreen(receiptId: receiptId),
                  settings: settings,
                );
              }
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
      ),
    );
  }
}