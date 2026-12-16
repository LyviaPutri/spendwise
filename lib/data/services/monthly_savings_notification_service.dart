import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:spendwise/domain/use_cases/calculate_monthly_savings_use_case.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';

class MonthlySavingsNotificationService {
  MonthlySavingsNotificationService._();

  static final MonthlySavingsNotificationService instance =
      MonthlySavingsNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const List<String> _bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  static String namaBulan(String period) {
    final parts = period.split('-');
    final bulan = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 1;
    return '${_bulan[(bulan - 1).clamp(0, 11)]} ${parts.first}';
  }

  Future<bool> _isAllowed() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    final enabled = await android.areNotificationsEnabled();
    return enabled ?? true;
  }

  Future<bool> showSavings(MonthlySavings savings) async {
    const androidDetails = AndroidNotificationDetails(
      'spendwise_savings_alert',
      'Monthly Savings Alert',
      channelDescription: 'Ucapan selamat saat pengeluaran bulan lalu di bawah anggaran',
      importance: Importance.high,
      priority: Priority.high,
    );

    final nominal = BudgetFormatters.formatRupiah(savings.saved);
    final bulan = namaBulan(savings.period);

    final payload = jsonEncode({
      'type': 'savings_alert',
      'itemId': savings.period,
    });

    try {
      final allowed = await _isAllowed();
      if (!allowed) {
        debugPrint('Monthly Savings Alert gagal: izin notifikasi dimatikan');
        return false;
      }
      await _plugin.show(
        2002,
        'Selamat, kamu hemat $nominal!',
        'Pengeluaran $bulan lebih rendah dari total anggaranmu. Pertahankan terus ya!',
        const NotificationDetails(android: androidDetails),
        payload: payload,
      );
      return true;
    } catch (e) {
      debugPrint('Monthly Savings Alert gagal: $e');
      return false;
    }
  }
}