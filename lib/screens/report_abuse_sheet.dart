import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

void showReportAbuseSheet(BuildContext context, String reportId) {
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
    builder: (ctx) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Laporkan Postingan Ini',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pilih alasan mengapa laporan ini melanggar aturan kampus:',
              style: TextStyle(color: Colors.grey),
            ),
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
      );
    },
  );
}

Future<void> _submitAbuseReport(
    BuildContext context, String reportId, String reason) async {
  final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
  final firestore = FirebaseFirestore.instance;

  // 1. Cek apakah user ini sudah pernah melaporkan postingan yang sama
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

  // 2. Simpan laporan penyalahgunaan
  await firestore.collection('abuse_reports').add({
    'reportId': reportId,
    'reporterUid': uid,
    'reason': reason,
    'createdAt': FieldValue.serverTimestamp(),
  });

  // 3. Hitung total laporan untuk postingan ini (Auto-Hide jika >= 3 laporan)
  final allReports = await firestore
      .collection('abuse_reports')
      .where('reportId', isEqualTo: reportId)
      .get();

  if (allReports.docs.length >= 3) {
    await firestore.collection('reports').doc(reportId).update({
      'isHidden': true,
    });
  }

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Terima kasih, laporanmu telah dikirim ke admin.')),
    );
  }
}