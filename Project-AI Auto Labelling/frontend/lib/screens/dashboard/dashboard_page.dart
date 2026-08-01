import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/widgets/neo_components.dart';
import '../../core/network/api_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({Key? key}) : super(key: key);

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _totalImages = 0;
  int _totalDirs = 0;
  bool _isLoading = true;
  String _username = '';

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    _username = prefs.getString('username') ?? 'User';
    
    final stats = await ApiService.fetchStats(_username);
    if (stats != null && mounted) {
      setState(() {
        _totalImages = stats['total_images'] ?? 0;
        _totalDirs = stats['total_directories'] ?? 0;
        _isLoading = false;
      });
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadStats,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NeoCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.analytics, size: 40, color: Colors.blue),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Halo, $_username!',
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                  ),
                                  const Text(
                                    'AI Vision & Auto Labelling',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Selamat datang di ruang kerja dataset Anda. Mulai ambil gambar dan kumpulkan data untuk model Machine Learning Anda!',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  const Text('Statistik Dataset', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NeoCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Text(
                                '$_totalImages',
                                style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: Colors.orange),
                              ),
                              const Text('Total Gambar', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: NeoCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Text(
                                '$_totalDirs',
                                style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: Colors.blue),
                              ),
                              const Text('Total Folder', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 32),
                  const Text('Info Fitur Saat Ini', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  NeoCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, color: Colors.blue, size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text('Model: Labeling Data Sampah', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              SizedBox(height: 4),
                              Text(
                                'Saat ini aplikasi difokuskan pada deteksi dan klasifikasi data sampah. '
                                'Ke depannya, kapabilitas AI dan fungsionalitas model ini dapat terus diperluas untuk mendeteksi berbagai jenis objek lain sesuai kebutuhan Anda.',
                                style: TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  const Text('Alur Kerja (Workflow)', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  
                  _buildStepCard(
                    icon: Icons.camera_alt,
                    color: Colors.green,
                    title: '1. Ambil Data Gambar',
                    description: 'Gunakan kamera untuk mengambil gambar objek. AI akan secara otomatis mendeteksi dan memberikan bounding box awal (Auto-Labelling).',
                  ),
                  const SizedBox(height: 12),
                  _buildStepCard(
                    icon: Icons.edit_note,
                    color: Colors.orange,
                    title: '2. Validasi Label Manual',
                    description: 'Masuk ke Manajemen Data untuk mengedit ukuran kotak (resize) atau mengubah nama kelas jika AI keliru mengenali objek.',
                  ),
                  const SizedBox(height: 12),
                  _buildStepCard(
                    icon: Icons.auto_awesome,
                    color: Colors.purple,
                    title: '3. Augmentasi & Export',
                    description: 'Gandakan variasi gambar (Flip, Grayscale) dan unduh dalam format YOLO (Deteksi) atau ImageNet (Klasifikasi) yang siap ditraining.',
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
    );
  }

  Widget _buildStepCard({required IconData icon, required Color color, required String title, required String description}) {
    return NeoCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              border: Border.all(color: Colors.black, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(description, style: const TextStyle(fontSize: 13, color: Colors.black87)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
