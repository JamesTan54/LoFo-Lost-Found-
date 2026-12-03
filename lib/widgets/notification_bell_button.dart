import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/item_detail_screen.dart';
import '../services/lofo_features_helper.dart';

class NotificationBellButton extends StatefulWidget {
  const NotificationBellButton({super.key});

  @override
  State<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  DateTime _lastReadTime = DateTime.now().subtract(const Duration(days: 7));
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadLastReadTime();
  }

  Future<void> _loadLastReadTime() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';
    final savedMillis = prefs.getInt('last_notif_read_$uid');

    if (mounted) {
      setState(() {
        if (savedMillis != null) {
          _lastReadTime = DateTime.fromMillisecondsSinceEpoch(savedMillis);
        }
        _isLoaded = true;
      });
    }
  }

  Future<void> _markAllAsRead() async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';
    await prefs.setInt('last_notif_read_$uid', now.millisecondsSinceEpoch);

    if (mounted) {
      setState(() {
        _lastReadTime = now;
      });
    }
  }

  void _showNotificationsSheet(
    BuildContext context,
    List<QueryDocumentSnapshot> otherReports,
    DateTime previousLastRead,
  ) {
    // Reset angka merah segera setelah lonceng dibuka
    _markAllAsRead();

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade500,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active, color: Color(0xFFC87038)),
                  const SizedBox(width: 8),
                  Text(
                    'Notifikasi Laporan Terbaru',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF3D2314),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: isDark ? Colors.grey.shade800 : Colors.grey.shade300),
            Expanded(
              child: otherReports.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada laporan baru dari pengguna lain.',
                        style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      itemCount: otherReports.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                      ),
                      itemBuilder: (context, index) {
                        final doc = otherReports[index];
                        final rawData = doc.data() as Map<String, dynamic>? ?? {};
                        final itemData = {'id': doc.id, ...rawData};

                        final String title = (itemData['title'] ?? 'Barang').toString();
                        final String location = (itemData['location'] ?? '-').toString();
                        final Timestamp? createdTs = itemData['createdAt'] as Timestamp?;
                        final DateTime createdTime = createdTs?.toDate() ?? DateTime.now();
                        final bool isUnread = createdTime.isAfter(previousLastRead);

                        return ListTile(
                          tileColor: isUnread
                              ? const Color(0xFFC87038).withValues(alpha: 0.08)
                              : null,
                          leading: CircleAvatar(
                            backgroundColor: isUnread
                                ? const Color(0xFFC87038)
                                : (isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                            child: Icon(
                              Icons.campaign,
                              color: isUnread ? Colors.white : Colors.grey,
                              size: 20,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Laporan Baru: $title',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: isUnread ? FontWeight.bold : FontWeight.w500,
                                    color: isDark ? Colors.white : Colors.black87,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (isUnread)
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(left: 6),
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            'Lokasi: $location • ${LofoFeaturesHelper.formatIncidentTime(createdTs)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ItemDetailScreen(itemData: itemData),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    if (!_isLoaded) {
      return IconButton(
        icon: const Icon(Icons.notifications_outlined, color: Colors.white),
        onPressed: () {},
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final allDocs = snapshot.data?.docs ?? [];

        // Filter hanya laporan yang dibuat oleh ORANG LAIN dan tidak disembunyikan
        final otherReports = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final isHidden = data['isHidden'] == true;
          final creatorId = (data['userId'] ?? '').toString();
          return !isHidden && creatorId != currentUserId;
        }).toList();

        // Hitung berapa laporan baru yang muncul setelah terakhir kali lonceng dibuka
        final unreadCount = otherReports.where((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final createdTs = data['createdAt'] as Timestamp?;
          if (createdTs == null) return false;
          return createdTs.toDate().isAfter(_lastReadTime);
        }).length;

        return IconButton(
          tooltip: 'Notifikasi',
          icon: Badge.count(
            count: unreadCount,
            isLabelVisible: unreadCount > 0,
            backgroundColor: Colors.red,
            textColor: Colors.white,
            child: const Icon(Icons.notifications_outlined, color: Colors.white),
          ),
          onPressed: () => _showNotificationsSheet(context, otherReports, _lastReadTime),
        );
      },
    );
  }
}