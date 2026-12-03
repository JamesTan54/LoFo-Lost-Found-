import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

class LofoFeaturesHelper {
  static final ScreenshotController _screenshotController = ScreenshotController();

  // ==========================================================
  // 1. FITUR WAKTU KEJADIAN (Date & Time Picker + Formatter)
  // ==========================================================
  static Future<void> pickIncidentDateTime(
      BuildContext context, Function(DateTime) onPicked) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (pickedDate == null || !context.mounted) return;

    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (pickedTime == null) return;

    onPicked(DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    ));
  }

  static String formatIncidentTime(dynamic timestamp) {
    if (timestamp == null) return 'Waktu tidak dicantumkan';
    if (timestamp is Timestamp) {
      return '${DateFormat('dd MMM yyyy • HH:mm').format(timestamp.toDate())} WIB';
    }
    return timestamp.toString();
  }

  // ==========================================================
  // 2. FITUR LAPOR PENYALAHGUNAAN (Bottom Sheet + Auto-Hide)
  // ==========================================================
  static void showReportAbuseSheet(BuildContext context, String reportId) {
    final List<String> reasons = [
      'Laporan Palsu / Prank',
      'Nomor WhatsApp Tidak Valid / Spam',
      'Barang Sudah Ditemukan tapi Belum Ditutup',
      'Konten atau Gambar Tidak Pantas',
    ];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Laporkan Postingan Ini',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Pilih alasan mengapa laporan ini melanggar aturan kampus:',
                style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ...reasons.map((reason) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flag_outlined, color: Colors.red),
                  title: Text(reason),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _submitAbuseReport(context, reportId, reason);
                  },
                )),
          ],
        ),
      ),
    );
  }

  static Future<void> _submitAbuseReport(
      BuildContext context, String reportId, String reason) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
    final firestore = FirebaseFirestore.instance;

    final existing = await firestore
        .collection('abuse_reports')
        .where('reportId', isEqualTo: reportId)
        .where('reporterUid', isEqualTo: uid)
        .get();

    if (existing.docs.isNotEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kamu sudah melaporkan postingan ini sebelumnya.')),
        );
      }
      return;
    }

    await firestore.collection('abuse_reports').add({
      'reportId': reportId,
      'reporterUid': uid,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final allReports = await firestore
        .collection('abuse_reports')
        .where('reportId', isEqualTo: reportId)
        .get();

    if (allReports.docs.length >= 3) {
      await firestore.collection('reports').doc(reportId).update({'isHidden': true});
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terima kasih, laporanmu telah dikirim ke admin.')),
      );
    }
  }

  // ==========================================================
  // 3. FITUR SHARE POSTER (Auto-Generate Gambar & Share)
  // ==========================================================
  static Future<void> shareReportAsPoster({
    required BuildContext context,
    required String title,
    required String status,
    required String location,
    required dynamic incidentTime,
    required String whatsapp,
    required String description,
    String? imageUrl,
  }) async {
    final bool isLost = status.toLowerCase() == 'hilang';
    final String timeText = formatIncidentTime(incidentTime);

    final Widget posterWidget = Container(
      width: 400,
      padding: const EdgeInsets.all(24),
      color: const Color(0xFFFAF6F0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          if (imageUrl != null && imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(imageUrl,
                  height: 200, width: double.infinity, fit: BoxFit.cover),
            ),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3E2723))),
          const SizedBox(height: 8),
          Text('📍 Lokasi: $location', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text('🕒 Waktu: $timeText', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text('📱 Hubungi WA: $whatsapp',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Catatan: $description',
              style: const TextStyle(fontSize: 14, color: Colors.black87),
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
          const Divider(height: 28),
          const Center(
            child: Text('Dilaporkan melalui Aplikasi LoFo Kampus',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey)),
          ),
        ],
      ),
    );

    try {
      final Uint8List imageBytes = await _screenshotController.captureFromWidget(
        Material(child: posterWidget),
        delay: const Duration(milliseconds: 100),
      );
      final directory = await getTemporaryDirectory();
      final imagePath = await File('${directory.path}/lofo_poster.png').create();
      await imagePath.writeAsBytes(imageBytes);

      await Share.shareXFiles(
        [XFile(imagePath.path)],
        text: '[$status] $title di $location. Hubungi WA: $whatsapp (via LoFo Kampus)',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membuat poster: $e')));
      }
    }
  }
}