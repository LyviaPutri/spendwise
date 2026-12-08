import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Menyimpan antrean rute notifikasi jika notifikasi masuk sebelum
/// navigator utama siap (misalnya saat aplikasi baru dibuka dari terminated state).
class FcmRoutingService {
  FcmRoutingService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static String? _pendingRoute;
  static Map<String, dynamic>? _pendingArguments;

  static Future<String?> getInstallationId() async {
    try {
      // Hubungkan ke FirebaseInstallations.instance.getId() setelah dependensi
      // firebase_installations ditambahkan dan diinisialisasi di main.dart.
      if (kDebugMode) {
        developer.log(
          'FID siap dihubungkan ke FirebaseInstallations.instance.getId().',
          name: 'FcmRoutingService',
        );
      }
      return null;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal mengambil Firebase Installation ID: $e',
          name: 'FcmRoutingService',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return null;
    }
  }

  static Future<String?> getFcmToken() async {
    try {
      // Hubungkan ke FirebaseMessaging.instance.getToken() setelah dependensi
      // firebase_messaging ditambahkan dan diinisialisasi di main.dart.
      if (kDebugMode) {
        developer.log(
          'FCM Token siap dihubungkan ke FirebaseMessaging.instance.getToken().',
          name: 'FcmRoutingService',
        );
      }
      return null;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal mengambil FCM Token: $e',
          name: 'FcmRoutingService',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return null;
    }
  }

  /// Menentukan rute tujuan berdasarkan data notifikasi (mis. dari FCM atau notifikasi lokal).
  static void handleNotificationPayload(Map<String, dynamic>? payload) {
    final target = (payload?['route'] ?? payload?['screen'] ?? '').toString();
    final routeName = _resolveRouteName(target, payload);

    final navigator = navigatorKey.currentState;
    if (navigator == null || !navigator.mounted) {
      _pendingRoute = routeName;
      _pendingArguments = payload;
      return;
    }

    navigator.pushNamed(routeName, arguments: payload);
  }

  /// Memproses rute tertunda setelah MaterialApp / MainNavigation selesai dipasang.
  static void consumePendingRoute() {
    final route = _pendingRoute;
    final args = _pendingArguments;
    if (route == null) return;

    _pendingRoute = null;
    _pendingArguments = null;

    final navigator = navigatorKey.currentState;
    if (navigator != null && navigator.mounted) {
      navigator.pushNamed(route, arguments: args);
    }
  }

  static String _resolveRouteName(
    String target,
    Map<String, dynamic>? payload,
  ) {
    switch (target) {
      case 'add_expense':
      case '/add-expense':
        return '/add-expense';
      case 'expense_list':
      case 'history':
      case '/expenses':
        return '/expenses';
      default:
        return payload?['amount'] != null ? '/add-expense' : '/';
    }
  }
}