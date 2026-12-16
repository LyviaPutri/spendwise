import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/app.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/ui/budgets/widgets/budget_screen.dart';
import 'package:spendwise/ui/budgets/widgets/budget_warning_modal.dart';

class BudgetNotificationService {
  BudgetNotificationService._();

  static final BudgetNotificationService instance =
      BudgetNotificationService._();

  static const String budgetChannelId = 'spendwise_budget_warning';
  static const String budgetChannelName = 'Peringatan Batas Anggaran';
  static const String budgetChannelDescription =
      'Notifikasi peringatan ketika pemakaian anggaran mencapai 80% atau 100%.';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> ensureInitialized() async {
    if (_isInitialized) return;
    _isInitialized = true;

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@drawable/ic_stat_spendwise');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings();
    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payloadStr = response.payload;
        if (payloadStr == null || payloadStr.trim().isEmpty) return;
        try {
          final dynamic decoded = json.decode(payloadStr);
          if (decoded is Map<String, dynamic>) {
            handleBudgetNotificationTap(decoded);
          }
        } catch (e, stackTrace) {
          if (kDebugMode) {
            developer.log(
              'Gagal mem-parsing payload notifikasi anggaran: $e',
              name: 'BudgetNotificationService',
              error: e,
              stackTrace: stackTrace,
            );
          }
        }
      },
    );

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          budgetChannelId,
          budgetChannelName,
          description: budgetChannelDescription,
          importance: Importance.high,
        ),
      );
      await androidPlugin.requestNotificationsPermission();
    }
  }

  Future<void> showBudgetThresholdNotification(
    BudgetThresholdAlert alert,
  ) async {
    try {
      await ensureInitialized();

      final int pct = alert.usagePercentage.round();
      final String spentText = BudgetFormatters.formatRupiah(alert.spentAmount);
      final String limitText =
          BudgetFormatters.formatRupiah(alert.monthlyLimit);

      final String title = alert.isExceeded
          ? 'Batas Anggaran ${alert.categoryName} Tercapai ($pct%)'
          : 'Peringatan Anggaran ${alert.categoryName} ($pct%)';

      final String body = alert.isExceeded
          ? 'Pengeluaran $spentText telah mencapai/melebihi batas $limitText.'
          : 'Pemakaian mencapai $spentText dari batas $limitText. Waspadai pengeluaran berikutnya.';

      final Map<String, dynamic> payload = <String, dynamic>{
        'itemId': alert.budgetId.toString(),
        'type': 'budget_alert',
        'categoryId': alert.categoryId.toString(),
        'periodMonthYear': alert.periodMonthYear,
      };

      final int notificationId =
          (alert.budgetId * 10) + (alert.isExceeded ? 2 : 1);

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        budgetChannelId,
        budgetChannelName,
        channelDescription: budgetChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'SpendWise Budget Alert',
      );
      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _localNotifications.show(
        notificationId,
        title,
        body,
        details,
        payload: json.encode(payload),
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal menampilkan notifikasi lokal anggaran: $e',
          name: 'BudgetNotificationService',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }

  void handleBudgetNotificationTap(Map<String, dynamic> payload) {
    final NavigatorState? navigator = navigatorKey.currentState;
    final BuildContext? context = navigatorKey.currentContext;
    if (navigator == null || context == null) return;

    final String type = (payload['type'] ?? '').toString().trim();
    if (type != 'budget_alert') return;

    final String itemId = (payload['itemId'] ?? '').toString().trim();
    final String categoryIdStr = (payload['categoryId'] ?? '').toString().trim();
    final int? targetBudgetId = int.tryParse(itemId);
    final int? targetCategoryId = int.tryParse(categoryIdStr);
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();

    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const BudgetScreen(),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (viewModel.summaries.isEmpty) {
        await viewModel.loadBudgets(showLoading: false);
      }

      final BuildContext? currentCtx = navigatorKey.currentContext;
      if (currentCtx == null || !currentCtx.mounted) return;

      List<BudgetThresholdAlert> matchedAlerts = const <BudgetThresholdAlert>[];

      if (targetCategoryId != null) {
        matchedAlerts = viewModel.activeAlerts
            .where((a) => a.categoryId == targetCategoryId)
            .toList(growable: false);
      } else if (targetBudgetId != null) {
        matchedAlerts = viewModel.activeAlerts
            .where((a) => a.budgetId == targetBudgetId)
            .toList(growable: false);
      }

      final List<BudgetThresholdAlert> alertsToShow =
          matchedAlerts.isNotEmpty ? matchedAlerts : viewModel.activeAlerts;

      if (alertsToShow.isNotEmpty) {
        BudgetWarningModal.show(
          currentCtx,
          alerts: alertsToShow,
        );
      }
    });
  }
}