import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_service.dart';
import '../../core/widgets/neo_components.dart';

class ExportWizardPage extends StatefulWidget {
  final Map<String, dynamic> directory;
  final String username;

  const ExportWizardPage({
    Key? key,
    required this.directory,
    required this.username,
  }) : super(key: key);

  @override
  State<ExportWizardPage> createState() => _ExportWizardPageState();
}

class _ExportWizardPageState extends State<ExportWizardPage> {
  String _exportType = 'yolo'; // 'yolo' or 'classification'
  
  // Ratios
  double _trainRatio = 0.7;
  double _valRatio = 0.2;
  double get _testRatio => 1.0 - _trainRatio - _valRatio;
  
  bool _augFlipH = false;
  bool _augBrightness = false;
  bool _augGrayscale = false;
  String _resizeOption = '640'; // 'None', '640', '416', '320'

  bool _isExporting = false;

  Future<void> _startExport() async {
    setState(() {
      _isExporting = true;
    });

    final augmentations = {
      'flip_horizontal': _augFlipH,
      'random_brightness': _augBrightness,
      'grayscale': _augGrayscale,
      'resize': _resizeOption,
    };

    final downloadUrl = await ApiService.exportDataset(
      username: widget.username,
      directoryId: widget.directory['id'],
      directoryName: widget.directory['name'] ?? 'dataset',
      exportType: _exportType,
      trainRatio: _trainRatio,
      valRatio: _valRatio,
      augmentations: augmentations,
    );

    setState(() {
      _isExporting = false;
    });

    if (downloadUrl != null) {
      final fullUrl = '${ApiService.baseUrl}$downloadUrl';
      final uri = Uri.parse(fullUrl);
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Download Manual'),
              content: SelectableText('Buka link ini di browser Anda:\n\n$fullUrl'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengekspor dataset. Pastikan folder tidak kosong.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      appBar: AppBar(
        title: const Text('Export & Augmentasi', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        backgroundColor: const Color(0xFFCDDC39),
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. Format Export Dataset',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                NeoCard(
                  padding: const EdgeInsets.all(0),
                  child: Column(
                    children: [
                      RadioListTile<String>(
                        title: const Text('YOLO (Deteksi Objek)'),
                        subtitle: const Text('Struktur images & labels untuk training YOLO'),
                        value: 'yolo',
                        groupValue: _exportType,
                        onChanged: (val) {
                          setState(() {
                            _exportType = val!;
                            if (_exportType == 'yolo') {
                              _resizeOption = '640';
                            }
                          });
                        },
                        activeColor: const Color(0xFF4CAF50),
                      ),
                      const Divider(height: 1, color: Colors.black),
                      RadioListTile<String>(
                        title: const Text('Klasifikasi Image'),
                        subtitle: const Text('Struktur folder per-kelas objek'),
                        value: 'classification',
                        groupValue: _exportType,
                        onChanged: (val) {
                          setState(() {
                            _exportType = val!;
                            if (_exportType == 'classification') {
                              _resizeOption = '224';
                            }
                          });
                        },
                        activeColor: const Color(0xFF4CAF50),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                
                Text(
                  '2. Pembagian Data (Train: ${(_trainRatio * 100).toInt()}% / Val: ${(_valRatio * 100).toInt()}% / Test: ${(_testRatio * 100).toInt()}%)',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                NeoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pilih Preset Pembagian Data:', style: TextStyle(fontWeight: FontWeight.bold)),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: '${_trainRatio}_${_valRatio}',
                        items: const [
                          DropdownMenuItem(value: '0.7_0.2', child: Text('Train 70% | Val 20% | Test 10%')),
                          DropdownMenuItem(value: '0.8_0.1', child: Text('Train 80% | Val 10% | Test 10%')),
                          DropdownMenuItem(value: '0.8_0.2', child: Text('Train 80% | Val 20% | Test 0%')),
                          DropdownMenuItem(value: '0.9_0.1', child: Text('Train 90% | Val 10% | Test 0%')),
                        ],
                        onChanged: (String? val) {
                          if (val != null) {
                            final parts = val.split('_');
                            setState(() {
                              _trainRatio = double.parse(parts[0]);
                              _valRatio = double.parse(parts[1]);
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                
                const Text(
                  '3. Data Augmentasi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                NeoCard(
                  padding: const EdgeInsets.all(0),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Resize Gambar:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            DropdownButton<String>(
                              isExpanded: true,
                              value: _resizeOption,
                              items: _exportType == 'yolo' 
                                ? const [
                                    DropdownMenuItem(value: 'None', child: Text('Original (Tidak)')),
                                    DropdownMenuItem(value: '640', child: Text('640x640 (Standar YOLOv8)')),
                                    DropdownMenuItem(value: '416', child: Text('416x416 (Standar YOLOv4)')),
                                    DropdownMenuItem(value: '320', child: Text('320x320 (Lebih Ringan)')),
                                  ]
                                : const [
                                    DropdownMenuItem(value: 'None', child: Text('Original (Tidak)')),
                                    DropdownMenuItem(value: '224', child: Text('224x224 (Standar Klasifikasi)')),
                                    DropdownMenuItem(value: '299', child: Text('299x299 (Inception)')),
                                  ],
                              onChanged: (val) => setState(() => _resizeOption = val!),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Colors.black),
                      CheckboxListTile(
                        title: const Text('Horizontal Flip'),
                        subtitle: const Text('Menggandakan data dengan membalik gambar (Bbox disesuaikan)'),
                        value: _augFlipH,
                        onChanged: (val) => setState(() => _augFlipH = val!),
                        activeColor: const Color(0xFF4CAF50),
                      ),
                      const Divider(height: 1, color: Colors.black),
                      CheckboxListTile(
                        title: const Text('Random Brightness'),
                        subtitle: const Text('Membuat variasi kecerahan gambar acak'),
                        value: _augBrightness,
                        onChanged: (val) => setState(() => _augBrightness = val!),
                        activeColor: const Color(0xFF4CAF50),
                      ),
                      const Divider(height: 1, color: Colors.black),
                      CheckboxListTile(
                        title: const Text('Grayscale (Hitam Putih)'),
                        subtitle: const Text('Menambahkan variasi gambar tanpa warna'),
                        value: _augGrayscale,
                        onChanged: (val) => setState(() => _augGrayscale = val!),
                        activeColor: const Color(0xFF4CAF50),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: NeoButton(
                    text: 'MULAI EXPORT (DOWNLOAD)',
                    onPressed: _startExport,
                    backgroundColor: Colors.orange,
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
          if (_isExporting)
            Container(
              color: Colors.black54,
              child: const Center(
                child: NeoCard(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.orange),
                      SizedBox(height: 16),
                      Text('Memproses Dataset...', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('Melakukan augmentasi & kompresi ZIP'),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
