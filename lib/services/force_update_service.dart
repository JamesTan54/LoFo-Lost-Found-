import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class ForceUpdateService {
  static Future<void> checkForUpdate(BuildContext context) async {
    try {
      // 1. Ambil nomor build versi aplikasi yang terpasang di HP saat ini
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      final int currentBuildNumber = int.tryParse(packageInfo.buildNumber) ?? 1;

      // 2. Ambil info versi terbaru dari koleksi 'app_config' -> dokumen 'version_info'
      final DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('version_info')
          .get();

      if (!doc.exists) return;

      final data = doc.data() as Map<String, dynamic>? ?? {};
      final int latestBuildNumber = (data['latestversioncode'] as num?)?.toInt() ?? 1;
      final String latestVersionName = (data['latestversionname'] ?? 'Terbaru').toString();
      final String releaseNotes = (data['releasenotes'] ?? 'Perbaikan bug dan pembaruan fitur.').toString();
      final String downloadUrl = (data['apkdownloadurl'] ?? '').toString().trim();

      // 3. Jika versi di HP lebih lama daripada di Firestore -> Tampilkan pop-up wajib update
      if (currentBuildNumber < latestBuildNumber && downloadUrl.isNotEmpty && context.mounted) {
        _showForceUpdateDialog(
          context: context,
          versionName: latestVersionName,
          releaseNotes: releaseNotes,
          downloadUrl: downloadUrl,
        );
      }
    } catch (_) {
      // Abaikan jika perangkat sedang offline agar aplikasi tetap bisa dibuka
    }
  }

  static void _showForceUpdateDialog({
    required BuildContext context,
    required String versionName,
    required String releaseNotes,
    required String downloadUrl,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false, // Tidak bisa ditutup dengan tap di luar dialog
      builder: (ctx) => PopScope(
        canPop: false, // Tidak bisa ditutup dengan tombol Back HP
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.system_update, color: Color(0xFFC87038), size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Update Wajib Tersedia',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Versi baru ($versionName) telah tersedia. Silakan update aplikasi LoFo untuk melanjutkan.',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              const Text(
                'Apa yang baru:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                releaseNotes,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC87038),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.download),
                label: const Text(
                  'Update Sekarang',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  final Uri uri = Uri.parse(downloadUrl);
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}