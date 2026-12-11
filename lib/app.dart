import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/services/fcm_service.dart';
import 'package:spendwise/ui/receipts/widgets/receipt_gallery_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final FcmService fcmService = FcmService(navigatorKey);

class SpendWiseApp extends StatelessWidget {
  const SpendWiseApp({super.key});

  static const String homeRoute = '/';
  static const String detailRoute = '/detail';
  static const String receiptGalleryRoute = '/receipts';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpendWise',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      initialRoute: homeRoute,
      onGenerateRoute: (RouteSettings settings) {
        switch (settings.name) {
          case homeRoute:
            return MaterialPageRoute<void>(
              builder: (_) => const _FcmBootstrapScreen(),
              settings: settings,
            );
          case receiptGalleryRoute:
            return MaterialPageRoute<void>(
              builder: (_) => const ReceiptGalleryScreen(),
              settings: settings,
            );
          case detailRoute:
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
    );
  }
}

class _FcmBootstrapScreen extends StatelessWidget {
  const _FcmBootstrapScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SpendWise')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _RegistrationCard(),
          const SizedBox(height: 16),
          const Text(
            'SpendWise App - Area Febiola siap dikerjakan!',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => Navigator.pushNamed(
              context,
              SpendWiseApp.receiptGalleryRoute,
            ),
            icon: const Icon(Icons.photo_library),
            label: const Text('Buka Galeri Struk (Modul 2)'),
          ),
        ],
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

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status perangkat FCM', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            ValueListenableBuilder<AuthorizationStatus?>(
              valueListenable: fcmService.authorizationStatus,
              builder: (context, status, _) {
                return Text('Izin notifikasi: ${status ?? "belum diketahui"}');
              },
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<String?>(
              valueListenable: fcmService.installationId,
              builder: (context, id, _) {
                if (id == null) {
                  return const Row(
                    children: [
                      SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Mendaftarkan perangkat ke FCM...'),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(id, style: textTheme.bodySmall),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: id));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Installation ID berhasil disalin'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Salin Installation ID'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}