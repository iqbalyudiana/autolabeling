import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_service.dart';
import '../../core/widgets/neo_components.dart';
import 'local_label_validation_page.dart';
import 'realtime_camera_page.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({Key? key}) : super(key: key);

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  final ImagePicker _picker = ImagePicker();
  
  bool _isLoading = false;
  String _username = '';
  
  List<dynamic> _directories = [];
  int? _selectedDirectoryId;
  Map<int, String> _classes = {};

  // Multi-image selection and review state
  List<File> _selectedImages = [];
  List<Map<String, dynamic>?> _predictions = [];
  List<Size?> _imageSizes = [];
  int _currentPage = 0;
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadClasses();
  }
  
  Future<void> _loadClasses() async {
    final classesData = await ApiService.fetchClasses();
    if (classesData != null && classesData['classes'] != null) {
      final clsMap = classesData['classes'] as Map;
      setState(() {
        _classes = clsMap.map((key, value) => MapEntry(int.parse(key.toString()), value.toString()));
      });
    }
  }
  
  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _username = prefs.getString('username') ?? '';
    });
    
    if (_username.isNotEmpty) {
      final dirs = await ApiService.fetchDirectories(_username);
      setState(() {
        _directories = dirs ?? [];
        if (_directories.isNotEmpty) {
          _selectedDirectoryId = _directories[0]['id'];
        }
      });
    }
  }

  Future<void> _pickImages(ImageSource source) async {
    if (_selectedDirectoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih atau buat folder terlebih dahulu!')),
      );
      return;
    }
    
    try {
      List<XFile> pickedFiles = [];
      if (source == ImageSource.gallery) {
        pickedFiles = await _picker.pickMultiImage();
      } else {
        final XFile? file = await _picker.pickImage(source: source);
        if (file != null) pickedFiles.add(file);
      }

      if (pickedFiles.isNotEmpty) {
        final newFiles = pickedFiles.map((e) => File(e.path)).toList();

        setState(() {
          _selectedImages.addAll(newFiles);
          for (int i = 0; i < newFiles.length; i++) {
            _predictions.add(null);
            _imageSizes.add(null);
          }
          _isLoading = true;
        });

        final int startIndex = _selectedImages.length - newFiles.length;
        await Future.wait([
          for (int i = startIndex; i < _selectedImages.length; i++) _fetchPreviewData(i)
        ]);

        setState(() {
          _isLoading = false;
          _currentPage = _selectedImages.length - 1;
        });

        if (_pageController.hasClients) {
          _pageController.jumpToPage(_currentPage);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar: $e')),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchPreviewData(int index) async {
    final file = _selectedImages[index];
    
    // Get image size
    final Completer<Size> completer = Completer();
    final ImageProvider imageProvider = FileImage(file);
    imageProvider.resolve(const ImageConfiguration()).addListener(
      ImageStreamListener((ImageInfo info, bool _) {
        if (!completer.isCompleted) {
          completer.complete(Size(info.image.width.toDouble(), info.image.height.toDouble()));
        }
      }, onError: (dynamic error, StackTrace? stackTrace) {
        if (!completer.isCompleted) completer.complete(const Size(400, 400));
      }),
    );
    _imageSizes[index] = await completer.future;

    // Get prediction for preview
    final result = await ApiService.uploadImage(file);
    _predictions[index] = result;
  }

  Future<void> _uploadAllToFolder() async {
    if (_selectedImages.isEmpty) return;
    
    setState(() {
      _isLoading = true;
    });

    int successCount = 0;
    for (int i = 0; i < _selectedImages.length; i++) {
      final file = _selectedImages[i];
      final pred = _predictions[i];
      final size = _imageSizes[i];
      
      String? labelsJson;
      String? newClassName;
      
      if (pred != null && size != null) {
        List<dynamic> yoloLabels = [];
        
        if (pred['predictions'] != null && pred['predictions'].isNotEmpty) {
          final p = pred['predictions'][0];
          newClassName = p['class_name'] ?? "Unknown";
          
          if (p['bbox'] != null) {
            double x1 = p['bbox']['x1'].toDouble();
            double y1 = p['bbox']['y1'].toDouble();
            double x2 = p['bbox']['x2'].toDouble();
            double y2 = p['bbox']['y2'].toDouble();
            
            double w = x2 - x1;
            double h = y2 - y1;
            double xC = x1 + w / 2;
            double yC = y1 + h / 2;
            
            yoloLabels.add({
              'class_id': p['class_id'],
              'x_c_norm': (xC / size.width).clamp(0.0, 1.0),
              'y_c_norm': (yC / size.height).clamp(0.0, 1.0),
              'w_norm': (w / size.width).clamp(0.0, 1.0),
              'h_norm': (h / size.height).clamp(0.0, 1.0),
            });
          }
        }
        
        labelsJson = jsonEncode(yoloLabels);
      }
      
      final result = await ApiService.uploadDataset(
        file, 
        _username, 
        _selectedDirectoryId!,
        labelsJson: labelsJson,
        newClassName: newClassName,
      );
      
      if (result != null) {
        successCount++;
      }
    }

    setState(() {
      _isLoading = false;
      _selectedImages = [];
      _predictions = [];
      _imageSizes = [];
      _currentPage = 0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Berhasil menyimpan $successCount gambar ke folder!')),
    );
  }

  void _openFullScreenEditor() async {
    final file = _selectedImages[_currentPage];
    final size = _imageSizes[_currentPage];
    final pred = _predictions[_currentPage];
    
    if (size == null) return;

    // Convert absolute predictions to YOLO format for the editor
    List<dynamic> initialYolo = [];
    if (pred != null && pred['predictions'] != null) {
      for (var p in pred['predictions']) {
        if (p['bbox'] != null) {
          double x1 = p['bbox']['x1'].toDouble();
          double y1 = p['bbox']['y1'].toDouble();
          double x2 = p['bbox']['x2'].toDouble();
          double y2 = p['bbox']['y2'].toDouble();
          
          double w = x2 - x1;
          double h = y2 - y1;
          double xC = x1 + w / 2;
          double yC = y1 + h / 2;
          
          initialYolo.add({
            'class_id': p['class_id'],
            'x_c_norm': (xC / size.width).clamp(0.0, 1.0),
            'y_c_norm': (yC / size.height).clamp(0.0, 1.0),
            'w_norm': (w / size.width).clamp(0.0, 1.0),
            'h_norm': (h / size.height).clamp(0.0, 1.0),
          });
        }
      }
    }

    final newLabels = await Navigator.push<List<dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => LocalLabelValidationPage(
          imageFile: file,
          initialLabels: initialYolo,
          classes: _classes,
        ),
      ),
    );

    if (newLabels != null) {
      // Convert YOLO back to absolute format for CameraPage preview
      List<dynamic> newAbsolute = [];
      for (var yolo in newLabels) {
        double xC = yolo['x_c_norm'] * size.width;
        double yC = yolo['y_c_norm'] * size.height;
        double w = yolo['w_norm'] * size.width;
        double h = yolo['h_norm'] * size.height;
        
        newAbsolute.add({
          'class_id': yolo['class_id'],
          'class_name': _classes[yolo['class_id']] ?? 'Unknown',
          'confidence': 1.0,
          'bbox': {
            'x1': xC - w / 2,
            'y1': yC - h / 2,
            'x2': xC + w / 2,
            'y2': yC + h / 2,
          }
        });
      }
      
      setState(() {
        if (_predictions[_currentPage] == null) {
          _predictions[_currentPage] = {};
        }
        _predictions[_currentPage]!['predictions'] = newAbsolute;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dropdown Folder Tujuan
              const Text('Folder Tujuan:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedDirectoryId,
                    isExpanded: true,
                    hint: const Text('Pilih Folder Dataset'),
                    items: _directories.map((dir) {
                      return DropdownMenuItem<int>(
                        value: dir['id'],
                        child: Text(dir['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedDirectoryId = val;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NeoButton(
                text: 'Tes Kamera Realtime',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const RealtimeCameraPage()),
                  );
                },
                backgroundColor: const Color(0xFF03A9F4), // Warna biru
                textColor: Colors.white,
              ),
              const SizedBox(height: 24),

              // Area Tampilan Gambar Terakhir (Neo Brutalism Style)
              Container(
                height: 400,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      offset: Offset(6, 6),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: _selectedImages.isEmpty
                    ? const Center(
                        child: Text(
                          'Ambil gambar untuk dataset',
                          style: TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: _selectedImages.length,
                              onPageChanged: (index) {
                                setState(() { _currentPage = index; });
                              },
                              itemBuilder: (context, index) {
                                final file = _selectedImages[index];
                                final size = _imageSizes[index];
                                final pred = _predictions[index];
                                
                                if (size == null) {
                                  return const Center(child: CircularProgressIndicator(color: Colors.green));
                                }
                                
                                return Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: size.width,
                                      height: size.height,
                                      child: Stack(
                                        children: [
                                          Image.file(file, fit: BoxFit.cover),
                                          if (pred != null && pred['predictions'] != null)
                                            for (var p in pred['predictions'])
                                              if (p['bbox'] != null)
                                                Positioned(
                                                  left: p['bbox']['x1'].toDouble(),
                                                  top: p['bbox']['y1'].toDouble(),
                                                  width: (p['bbox']['x2'] - p['bbox']['x1']).toDouble(),
                                                  height: (p['bbox']['y2'] - p['bbox']['y1']).toDouble(),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      border: Border.all(color: Colors.orange, width: (size.width * 0.01).clamp(2.0, 10.0)),
                                                    ),
                                                    child: Align(
                                                      alignment: Alignment.topLeft,
                                                      child: Container(
                                                        color: Colors.orange,
                                                        padding: EdgeInsets.symmetric(horizontal: size.width * 0.01, vertical: size.width * 0.005),
                                                        child: Text(
                                                          '${p["class_name"]} (${(p["confidence"] * 100).toStringAsFixed(0)}%)',
                                                          style: TextStyle(
                                                            color: Colors.black, 
                                                            fontWeight: FontWeight.bold, 
                                                            fontSize: (size.width * 0.03).clamp(12.0, 60.0),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (_selectedImages.length > 1)
                            Positioned(
                              bottom: 12,
                              left: 0, 
                              right: 0,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white, width: 1),
                                  ),
                                  child: Text(
                                    '${_currentPage + 1} / ${_selectedImages.length}',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                          if (_isLoading)
                            Container(
                              color: Colors.black.withOpacity(0.3),
                              child: const Center(
                                child: CircularProgressIndicator(color: Colors.green),
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 32),
              
              // Tombol Aksi
              if (_selectedImages.isEmpty)
                Row(
                  children: [
                    Expanded(
                      child: NeoButton(
                        onPressed: () => _pickImages(ImageSource.camera),
                        text: 'KAMERA',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: NeoButton(
                        onPressed: () => _pickImages(ImageSource.gallery),
                        text: 'UPLOAD GAMBAR',
                        backgroundColor: Colors.white,
                        textColor: Colors.black,
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    const Text('Edit Bounding Box & Gambar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _openFullScreenEditor,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                border: Border.all(color: Colors.black, width: 2),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(2, 2))],
                              ),
                              child: const Text('EDIT\nKOTAK', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                final pred = _predictions[_currentPage];
                                if (pred != null && pred['predictions'] != null) {
                                  pred['predictions'] = [];
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                border: Border.all(color: Colors.black, width: 2),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(2, 2))],
                              ),
                              child: const Text('HAPUS\nKOTAK', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedImages.removeAt(_currentPage);
                                _predictions.removeAt(_currentPage);
                                _imageSizes.removeAt(_currentPage);
                                if (_currentPage >= _selectedImages.length && _currentPage > 0) {
                                  _currentPage--;
                                }
                                if (_pageController.hasClients && _selectedImages.isNotEmpty) {
                                  _pageController.jumpToPage(_currentPage);
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                border: Border.all(color: Colors.black, width: 2),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(2, 2))],
                              ),
                              child: const Text('HAPUS\nGBR', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Tambah Gambar atau Simpan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: NeoButton(
                            onPressed: () => _pickImages(ImageSource.camera),
                            text: '+ KAMERA',
                            backgroundColor: Colors.blue,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: NeoButton(
                            onPressed: () => _pickImages(ImageSource.gallery),
                            text: '+ GALERI',
                            backgroundColor: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: NeoButton(
                            onPressed: _uploadAllToFolder,
                            text: 'SIMPAN KE FOLDER',
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: NeoButton(
                            onPressed: () {
                              setState(() {
                                _selectedImages = [];
                                _predictions = [];
                                _imageSizes = [];
                                _currentPage = 0;
                              });
                            },
                            text: 'BATAL',
                            backgroundColor: Colors.red,
                            textColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
