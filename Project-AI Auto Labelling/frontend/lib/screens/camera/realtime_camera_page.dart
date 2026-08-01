import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../../core/network/api_service.dart';

class RealtimeCameraPage extends StatefulWidget {
  const RealtimeCameraPage({Key? key}) : super(key: key);

  @override
  State<RealtimeCameraPage> createState() => _RealtimeCameraPageState();
}

class _RealtimeCameraPageState extends State<RealtimeCameraPage> {
  CameraController? _controller;
  List<CameraDescription>? cameras;
  bool _isInitialized = false;
  
  Timer? _timer;
  bool _isProcessing = false;
  
  List<dynamic> _predictions = [];
  double _imageWidth = 0;
  double _imageHeight = 0;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      cameras = await availableCameras();
      if (cameras != null && cameras!.isNotEmpty) {
        _controller = CameraController(
          cameras![0], // Gunakan kamera utama (belakang)
          ResolutionPreset.medium,
          enableAudio: false,
        );
        
        await _controller!.initialize();
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
          
          // Mulai loop deteksi otomatis
          _startDetectionLoop();
        }
      }
    } catch (e) {
      print('Error menginisialisasi kamera: $e');
    }
  }

  void _startDetectionLoop() {
    // Ambil gambar setiap 1.5 detik (1500ms) agar tidak terlalu berat di jaringan (WiFi)
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
      if (!_isInitialized || _isProcessing || _controller == null || !_controller!.value.isInitialized) {
        return;
      }
      
      _isProcessing = true;
      try {
        // Ambil gambar dari kamera
        final XFile file = await _controller!.takePicture();
        final File imageFile = File(file.path);
        
        // Dapatkan resolusi aktual gambar yang baru saja difoto (hanya jika dimensinya belum diset)
        if (_imageWidth == 0 || _imageHeight == 0) {
           final decodedImage = await decodeImageFromList(imageFile.readAsBytesSync());
           _imageWidth = decodedImage.width.toDouble();
           _imageHeight = decodedImage.height.toDouble();
        }
        
        // Kirim ke API FastAPI di Laptop
        final result = await ApiService.uploadImage(imageFile);
        
        if (mounted && result != null && result.containsKey('predictions')) {
          setState(() {
            _predictions = result['predictions'];
          });
        }
        
        // Hapus file gambar sementara untuk menghemat memori
        if (await imageFile.exists()) {
           await imageFile.delete();
        }
      } catch (e) {
        print('Error pada deteksi: $e');
      } finally {
        if (mounted) _isProcessing = false;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized || _controller == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.green)),
      );
    }
    
    // Tampilan preview kamera yang aspek rasionya disesuaikan
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Deteksi Sampah'),
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
      ),
      backgroundColor: Colors.black,
      body: Center(
        child: AspectRatio(
          aspectRatio: 1 / _controller!.value.aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Preview Kamera
              CameraPreview(_controller!),
              
              // Hamparan Kotak Penanda (Bounding Box)
              if (_predictions.isNotEmpty)
                CustomPaint(
                  painter: BoundingBoxPainter(
                    predictions: _predictions,
                    imageWidth: _imageWidth,
                    imageHeight: _imageHeight,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class BoundingBoxPainter extends CustomPainter {
  final List<dynamic> predictions;
  final double imageWidth;
  final double imageHeight;

  BoundingBoxPainter({
    required this.predictions,
    required this.imageWidth,
    required this.imageHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth == 0 || imageHeight == 0) return;

    final double scaleX = size.width / imageWidth;
    final double scaleY = size.height / imageHeight;

    final paintBox = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final paintTextBg = Paint()..color = Colors.greenAccent;

    for (var p in predictions) {
      if (p['bbox'] != null) {
        final bbox = p['bbox'];
        final double left = bbox['x1'].toDouble() * scaleX;
        final double top = bbox['y1'].toDouble() * scaleY;
        final double right = bbox['x2'].toDouble() * scaleX;
        final double bottom = bbox['y2'].toDouble() * scaleY;

        final rect = Rect.fromLTRB(left, top, right, bottom);
        canvas.drawRect(rect, paintBox);

        final textSpan = TextSpan(
          text: '${p['class_name'] ?? 'Unknown'} (${((p['confidence'] ?? 0) * 100).toStringAsFixed(0)}%)',
          style: const TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold),
        );
        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();

        canvas.drawRect(
          Rect.fromLTWH(left, top - textPainter.height - 4, textPainter.width + 8, textPainter.height + 4),
          paintTextBg,
        );
        textPainter.paint(canvas, Offset(left + 4, top - textPainter.height - 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant BoundingBoxPainter oldDelegate) {
    return oldDelegate.predictions != predictions;
  }
}
