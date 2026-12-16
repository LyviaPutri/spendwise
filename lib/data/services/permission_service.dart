import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PermissionService {
  PermissionService._();

  static final PermissionService instance = PermissionService._();

  static const String _introKey = 'permission_intro_shown';

  Widget _item(IconData icon, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF2563EB)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(desc),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> showIntroIfNeeded(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_introKey) ?? false) return;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Izin yang dibutuhkan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _item(
              Icons.camera_alt_outlined,
              'Kamera',
              'Untuk memotret struk belanja agar nominalnya terbaca otomatis.',
            ),
            _item(
              Icons.photo_library_outlined,
              'Galeri',
              'Untuk memilih foto struk yang sudah ada. Kamu yang memilih foto, aplikasi tidak membaca seluruh galeri.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    await prefs.setBool(_introKey, true);
    await Permission.camera.request();
  }

  Future<bool> ensureCamera(BuildContext context) async {
    var status = await Permission.camera.status;
    if (status.isGranted) return true;
    status = await Permission.camera.request();
    if (status.isGranted) return true;
    if (!context.mounted) return false;
    if (status.isPermanentlyDenied) {
      await _showSettingsDialog(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin kamera dibutuhkan untuk memotret struk'),
        ),
      );
    }
    return false;
  }

  Future<void> _showSettingsDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Izin kamera ditolak'),
        content: const Text(
          'Aktifkan izin kamera di Pengaturan agar kamu bisa memotret struk. Kamu tetap bisa memilih foto dari galeri.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
  }
}