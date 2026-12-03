import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/app_logger.dart';
import '../services/lofo_features_helper.dart';

class ItemDetailScreen extends StatelessWidget {
  final Map<String, dynamic> itemData;

  const ItemDetailScreen({super.key, required this.itemData});

  static const Color darkHeaderColor = Color(0xFF3D2314);
  static const Color primaryColor = Color(0xFFC87038);
  static const Color whatsappColor = Color(0xFF25D366);

  String _extractPhoneNumber(Map<String, dynamic> data) {
    final possibleKeys = [
      'contactPhone',
      'contact_phone',
      'phone',
      'phoneNumber',
      'phone_number',
      'whatsapp',
      'noHp',
    ];

    for (var key in possibleKeys) {
      if (data.containsKey(key) && data[key] != null) {
        final val = data[key].toString().trim();
        if (val.isNotEmpty) {
          return val;
        }
      }
    }
    return '';
  }

  Future<void> _openWhatsApp(BuildContext context, String rawPhone, String title) async {
    if (rawPhone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor telepon tidak tersedia')),
      );
      return;
    }

    String formattedPhone = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (formattedPhone.startsWith('0')) {
      formattedPhone = '62${formattedPhone.substring(1)}';
    }

    final String message = Uri.encodeComponent(
      'Halo, saya menghubungi Anda terkait laporan "$title" di aplikasi LoFo.',
    );

    final Uri waUrl = Uri.parse('https://wa.me/$formattedPhone?text=$message');

    try {
      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka WhatsApp: $e')),
        );
      }
    }
  }

  Widget _buildImageWidget(String imageUrl, {required BoxFit fit, required Widget fallback}) {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return fallback;

    if (trimmed.startsWith('data:image')) {
      try {
        final base64Str = trimmed.split(',').last;
        final Uint8List bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          fit: fit,
          errorBuilder: (_, __, ___) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    if (kIsWeb || trimmed.startsWith('http://') || trimmed.startsWith('https://') || trimmed.startsWith('blob:')) {
      return Image.network(
        trimmed,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return Image.file(
      File(trimmed),
      fit: fit,
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  void _showFullImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: _buildImageWidget(
                  imageUrl,
                  fit: BoxFit.contain,
                  fallback: const Icon(
                    Icons.broken_image,
                    color: Colors.white54,
                    size: 64,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: SafeArea(
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.6),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 26),
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String itemId = (itemData['id'] ?? itemData['docId'] ?? '').toString();
    final String title = (itemData['title'] ?? 'Tanpa Judul').toString();
    final String location = (itemData['location'] ?? '-').toString();
    final String description = (itemData['description'] ?? '-').toString();
    final String imageUrl = (itemData['imageUrl'] ?? '').toString();
    final String phone = _extractPhoneNumber(itemData);
    final dynamic incidentTime = itemData['incidentTime'] ?? itemData['createdAt'];

    final String rawType = (itemData['type'] ?? itemData['status'] ?? 'lost').toString().toLowerCase();
    final bool isLost = rawType == 'lost' || rawType == 'hilang' || rawType == 'barang hilang';
    final String displayStatus = isLost ? 'Hilang' : 'Ditemukan';

    final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final bool isOwner = currentUserId != null && currentUserId == (itemData['userId'] ?? '').toString();

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFFAF7F5),
      appBar: AppBar(
        backgroundColor: darkHeaderColor,
        foregroundColor: Colors.white,
        title: const Text(
          'Detail Laporan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          if (itemId.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.flag_outlined),
              tooltip: 'Laporkan Penyalahgunaan',
              onPressed: () => LofoFeaturesHelper.showReportAbuseSheet(context, itemId),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gambar Barang
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: imageUrl.trim().isNotEmpty
                  ? GestureDetector(
                      onTap: () => _showFullImage(context, imageUrl),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: _buildImageWidget(
                              imageUrl,
                              fit: BoxFit.cover,
                              fallback: _buildPlaceholderImage(isDark),
                            ),
                          ),
                          Positioned(
                            bottom: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.fullscreen,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : _buildPlaceholderImage(isDark),
            ),
            const SizedBox(height: 16),

            // Judul & Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : darkHeaderColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isLost ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: isLost ? Colors.red : Colors.green),
                  ),
                  child: Text(
                    displayStatus,
                    style: TextStyle(
                      color: isLost ? Colors.red[800] : Colors.green[800],
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: isDark ? Colors.grey.shade800 : null),

            // Lokasi
            Row(
              children: [
                const Icon(Icons.location_on, color: primaryColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Lokasi', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey, fontSize: 12)),
                      Text(
                        location,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Waktu Kejadian
            Row(
              children: [
                const Icon(Icons.access_time_filled, color: primaryColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waktu Kejadian', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey, fontSize: 12)),
                      Text(
                        LofoFeaturesHelper.formatIncidentTime(incidentTime),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Telepon & WhatsApp Button
            Row(
              children: [
                const Icon(Icons.phone, color: primaryColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nomor WhatsApp', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey, fontSize: 12)),
                      Text(
                        phone.isNotEmpty ? phone : 'Tidak ada nomor',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: phone.isNotEmpty
                              ? (isDark ? Colors.white : Colors.black87)
                              : Colors.red[400],
                        ),
                      ),
                    ],
                  ),
                ),
                if (phone.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: () => _openWhatsApp(context, phone, title),
                    icon: const Icon(Icons.chat, color: Colors.white, size: 18),
                    label: const Text('WhatsApp', style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: whatsappColor),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: isDark ? Colors.grey.shade800 : null),

            // Deskripsi
            Text(
              'Deskripsi Detail',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : darkHeaderColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: isDark ? Colors.grey[200] : Colors.black87,
              ),
            ),
            const SizedBox(height: 24),

            // TOMBOL SHARE POSTER (Untuk Semua User)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () => LofoFeaturesHelper.shareReportAsPoster(
                  context: context,
                  title: title,
                  status: displayStatus,
                  location: location,
                  incidentTime: incidentTime,
                  whatsapp: phone.isNotEmpty ? phone : '-',
                  description: description,
                  imageUrl: imageUrl,
                ),
                icon: const Icon(Icons.share, color: primaryColor),
                label: const Text(
                  'BAGIKAN POSTER INFO',
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: primaryColor, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            // TOMBOL KHUSUS PEMBUAT LAPORAN: TANDAI DITEMUKAN
            if (isOwner && isLost) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (itemId.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('ID laporan tidak ditemukan')),
                      );
                      return;
                    }

                    await FirebaseFirestore.instance
                        .collection('reports')
                        .doc(itemId)
                        .update({
                      'type': 'Barang Ditemukan',
                      'foundAt': FieldValue.serverTimestamp(),
                    });

                    AppLogger.info('REPORT', 'Laporan $itemId ditandai Ditemukan');

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Status diubah menjadi Ditemukan. Laporan otomatis hilang dalam 30 menit.',
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.check_circle, color: Colors.white),
                  label: const Text(
                    'TANDAI SUDAH DITEMUKAN',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage(bool isDark) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.image_not_supported, size: 50, color: isDark ? Colors.grey[400] : Colors.grey),
        const SizedBox(height: 8),
        Text('Tidak Ada Gambar', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey)),
      ],
    );
  }
}