import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

class PosterShareHelper {
  static final ScreenshotController _screenshotController = ScreenshotController();

  static Future<void> shareReportAsPoster({
    required BuildContext context,
    required String title,
    required String status, // 'Hilang' atau 'Ditemukan'
    required String location,
    required String incidentTimeText,
    required String whatsapp,
    required String description,
    String? imageUrl,
  }) async {
    final bool isLost = status.toLowerCase() == 'hilang';

    // Desain Widget Poster yang akan di-capture menjadi gambar
    final Widget posterWidget = Container(
      width: 400,
      padding: const EdgeInsets.all(24),
      color: const Color(0xFFFAF6F0), // Warna background cream senada tema LoFo
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: isLost ? Colors.red.shade700 : Colors.green.shade700,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                isLost ? 'INFO BARANG HILANG' : 'INFO BARANG DITEMUKAN',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Foto Barang (jika ada)
          if (imageUrl != null && imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                imageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 16),

          // Nama Barang
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF3E2723),
            ),
          ),
          const SizedBox(height: 8),

          // Detail Lokasi & Waktu
          Text('📍 Lokasi: $location', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text('🕒 Waktu: $incidentTimeText', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text('📱 Hubungi WA: $whatsapp',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          // Deskripsi
          Text(
            'Catatan: $description',
            style: const TextStyle(fontSize: 14, color: Colors.black87),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const Divider(height: 28),

          // Watermark LoFo Kampus
          const Center(
            child: Text(
              'Dilaporkan melalui Aplikasi LoFo Kampus',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );

    try {
      // Render widget ke gambar PNG
      final Uint8List imageBytes = await _screenshotController.captureFromWidget(
        Material(child: posterWidget),
        delay: const Duration(milliseconds: 100),
      );

      // Simpan ke folder temporary HP
      final directory = await getTemporaryDirectory();
      final imagePath = await File('${directory.path}/lofo_poster.png').create();
      await imagePath.writeAsBytes(imageBytes);

      // Buka dialog Share (WA, IG Story, dll)
      await Share.shareXFiles(
        [XFile(imagePath.path)],
        text: '[$status] $title di $location. Hubungi WA: $whatsapp (via LoFo Kampus)',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat poster: $e')),
        );
      }
    }
  }
}