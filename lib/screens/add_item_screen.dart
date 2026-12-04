import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../routes/app_routes.dart';
import '../services/notification_service.dart';
import '../services/camera_service.dart';
import '../services/lofo_features_helper.dart';
import 'camera_capture_screen.dart';

class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();

  static const Color primaryColor = Color(0xFFE36414);
  static const Color headerColor = Color(0xFF0F4C5C);
  static const Color bgColor = Color(0xFFF4F7F8);

  final int _currentIndex = 1;

  // Form Field Controllers
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  final CameraService _cameraService = CameraService();
  XFile? _selectedImage;
  String? _base64ImageData;
  DateTime? _selectedIncidentTime;

  final String _reportType = 'Barang Hilang';
  String _selectedCategory = 'Dokumen / KTM';
  bool _isLoading = false;

  static const List<String> _categories = [
    'Dokumen / KTM',
    'Elektronik',
    'Kunci & Aksesoris',
    'Lainnya',
  ];

  void _onItemTapped(int index) {
    if (index == _currentIndex || _isLoading) return;

    if (index == 0) {
      Navigator.pushReplacementNamed(context, AppRoutes.home);
    } else if (index == 2) {
      Navigator.pushReplacementNamed(context, AppRoutes.myReports);
    }
  }

  String _compressAndEncodeBase64(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return 'data:image/jpeg;base64,${base64Encode(rawBytes)}';
    }
    final resized = decoded.width > 720 ? img.copyResize(decoded, width: 720) : decoded;
    final compressedJpg = img.encodeJpg(resized, quality: 70);
    return 'data:image/jpeg;base64,${base64Encode(compressedJpg)}';
  }

  void _showTopNotification({required String title, required String message}) {
    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 12,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_outline, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: TextStyle(
                          color: Colors.grey.shade200,
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    overlay.insert(overlayEntry);

    Future.delayed(const Duration(milliseconds: 3500), () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      XFile? image;
      if (source == ImageSource.camera) {
        image = await Navigator.push<XFile?>(
          context,
          MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
        );
      } else {
        final ImagePicker picker = ImagePicker();
        image = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 70,
        );
      }

      if (image != null) {
        final Uint8List bytes = await image.readAsBytes();
        final String encoded = _compressAndEncodeBase64(bytes);

        setState(() {
          _selectedImage = image;
          _base64ImageData = encoded;
          _imageUrlController.text = image!.name;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil gambar: $e')),
      );
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: primaryColor),
                title: const Text('Ambil Foto dari Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: primaryColor),
                title: const Text('Pilih File / Galeri Foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login terlebih dahulu.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final titleText = _titleController.text.trim();
    final locationText = _locationController.text.trim();
    final String finalImageUrl = _base64ImageData ?? _imageUrlController.text.trim();

    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'userId': user.uid,
        'type': _reportType,
        'category': _selectedCategory,
        'foundAt': null,
        'title': titleText,
        'location': locationText,
        'phone': _phoneController.text.trim(),
        'imageUrl': finalImageUrl,
        'description': _descriptionController.text.trim(),
        'incidentTime': Timestamp.fromDate(_selectedIncidentTime ?? DateTime.now()),
        'createdAt': FieldValue.serverTimestamp(),
        'isHidden': false,
      });

      NotificationService.showNotification(
        title: 'Laporan Berhasil Dibuat! 📢',
        body: 'Barang "$titleText" di $locationText telah tercatat.',
      );

      if (mounted) {
        _showTopNotification(
          title: 'Laporan Berhasil Dibuat! 📢',
          message: 'Barang "$titleText" ($_selectedCategory) di $locationText telah dicatat.',
        );
      }

      // Reset Form Input
      _titleController.clear();
      _locationController.clear();
      _phoneController.clear();
      _imageUrlController.clear();
      _descriptionController.clear();
      setState(() {
        _selectedImage = null;
        _base64ImageData = null;
        _selectedIncidentTime = null;
        _selectedCategory = 'Dokumen / KTM';
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menambahkan laporan: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    _imageUrlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('Tambah Laporan Barang'),
        backgroundColor: headerColor,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Input Nama Barang
                      TextFormField(
                        controller: _titleController,
                        enabled: !_isLoading,
                        style: const TextStyle(color: Colors.black87),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.shopping_bag_outlined),
                          prefixIconColor: headerColor,
                          hintText: 'Nama Barang',
                          hintStyle: TextStyle(color: Colors.grey.shade600),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        validator: (v) => v == null || v.isEmpty ? 'Nama barang wajib diisi' : null,
                      ),
                      const SizedBox(height: 12),

                      // Pilihan Kategori Barang
                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.category_outlined, color: headerColor),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        items: _categories
                            .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                            .toList(),
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                if (val != null) setState(() => _selectedCategory = val);
                              },
                      ),
                      const SizedBox(height: 12),

                      // Input Lokasi
                      TextFormField(
                        controller: _locationController,
                        enabled: !_isLoading,
                        style: const TextStyle(color: Colors.black87),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.location_on_outlined),
                          prefixIconColor: headerColor,
                          hintText: 'Lokasi Ditemukan / Hilang di Kampus',
                          hintStyle: TextStyle(color: Colors.grey.shade600),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        validator: (v) => v == null || v.isEmpty ? 'Lokasi wajib diisi' : null,
                      ),
                      const SizedBox(height: 12),

                      // Input Waktu Kejadian
                      InkWell(
                        onTap: _isLoading
                            ? null
                            : () => LofoFeaturesHelper.pickIncidentDateTime(context, (picked) {
                                  setState(() => _selectedIncidentTime = picked);
                                }),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.access_time, color: headerColor),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _selectedIncidentTime == null
                                      ? 'Pilih Waktu Kejadian (Opsional)'
                                      : LofoFeaturesHelper.formatIncidentTime(
                                          Timestamp.fromDate(_selectedIncidentTime!),
                                        ),
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: _selectedIncidentTime == null
                                        ? Colors.grey.shade600
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                              const Icon(Icons.calendar_today, size: 18, color: primaryColor),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Input No HP
                      TextFormField(
                        controller: _phoneController,
                        enabled: !_isLoading,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: Colors.black87),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.phone_outlined),
                          prefixIconColor: headerColor,
                          hintText: 'Nomor Telepon / WhatsApp',
                          hintStyle: TextStyle(color: Colors.grey.shade600),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        validator: (v) => v == null || v.isEmpty ? 'Nomor telepon wajib diisi' : null,
                      ),
                      const SizedBox(height: 12),

                      // Input URL Gambar & Tombol Kamera
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _imageUrlController,
                              enabled: !_isLoading,
                              style: const TextStyle(color: Colors.black87),
                              onChanged: (_) => setState(() {
                                _selectedImage = null;
                                _base64ImageData = null;
                              }),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.image_outlined),
                                prefixIconColor: headerColor,
                                hintText: 'URL Gambar (Opsional)',
                                hintStyle: TextStyle(color: Colors.grey.shade600),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _isLoading ? null : _showImageSourceOptions,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Icon(Icons.camera_alt),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Box Pratinjau Gambar
                      Container(
                        width: double.infinity,
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: _selectedImage != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: kIsWeb
                                    ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                                    : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                              )
                            : _imageUrlController.text.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      _imageUrlController.text,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => const Center(
                                        child: Text('Gagal memuat URL gambar'),
                                      ),
                                    ),
                                  )
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_photo_alternate_outlined, size: 40, color: Colors.grey),
                                      SizedBox(height: 8),
                                      Text(
                                        'Pratinjau foto kamera / URL akan muncul di sini',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    ],
                                  ),
                      ),
                      const SizedBox(height: 12),

                      // Input Deskripsi
                      TextFormField(
                        controller: _descriptionController,
                        enabled: !_isLoading,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.black87),
                        decoration: InputDecoration(
                          prefixIcon: const Padding(
                            padding: EdgeInsets.only(bottom: 32),
                            child: Icon(Icons.description_outlined),
                          ),
                          prefixIconColor: headerColor,
                          hintText: 'Deskripsi Detail',
                          hintStyle: TextStyle(color: Colors.grey.shade600),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Tombol Simpan Laporan
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _submitReport,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text(
                                  'Kirim Laporan',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: Center(
                child: Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: primaryColor),
                        SizedBox(height: 16),
                        Text(
                          'Menyimpan Laporan...',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: headerColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onItemTapped,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_box_outlined),
            label: 'Lapor',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Laporan Saya',
          ),
        ],
      ),
    );
  }
}