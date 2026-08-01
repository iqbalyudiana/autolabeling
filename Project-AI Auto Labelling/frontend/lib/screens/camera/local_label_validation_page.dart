import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/widgets/neo_components.dart';

class LocalLabelValidationPage extends StatefulWidget {
  final File imageFile;
  final List<dynamic> initialLabels; // In YOLO format: {class_id, x_c_norm, y_c_norm, w_norm, h_norm}
  final Map<int, String> classes;

  const LocalLabelValidationPage({
    Key? key,
    required this.imageFile,
    required this.initialLabels,
    required this.classes,
  }) : super(key: key);

  @override
  State<LocalLabelValidationPage> createState() => _LocalLabelValidationPageState();
}

class _LocalLabelValidationPageState extends State<LocalLabelValidationPage> {
  bool _isLoading = true;
  late List<dynamic> _labels;
  int? _selectedBoxIndex;
  
  double _imageWidth = 0;
  double _imageHeight = 0;
  late ImageProvider _imageProvider;

  // Variables for dragging/resizing
  Offset? _dragStart;
  Offset? _dragEnd;
  bool _isResizing = false;
  bool _isMoving = false;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    // Deep copy labels so we don't modify the original until saved
    _labels = List.from(widget.initialLabels.map((e) => Map<String, dynamic>.from(e)));
    _loadData();
  }

  Future<void> _loadData() async {
    _imageProvider = FileImage(widget.imageFile);
    
    final ImageStream stream = _imageProvider.resolve(const ImageConfiguration());
    final Completer<void> completer = Completer<void>();
    stream.addListener(ImageStreamListener((ImageInfo info, bool _) {
      if (mounted) {
        setState(() {
          _imageWidth = info.image.width.toDouble();
          _imageHeight = info.image.height.toDouble();
        });
      }
      if (!completer.isCompleted) completer.complete();
    }, onError: (dynamic error, StackTrace? stackTrace) {
      if (!completer.isCompleted) completer.complete();
    }));
    await completer.future;

    setState(() => _isLoading = false);
  }

  void _showClassSelector(int boxIndex) {
    if (widget.classes.isEmpty) return;
    
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFFF5FFF5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Pilih Kelas', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.classes.length,
                  itemBuilder: (context, index) {
                    final classId = widget.classes.keys.elementAt(index);
                    final className = widget.classes[classId]!;
                    return ListTile(
                      title: Text(className, style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () {
                        setState(() {
                          _labels[boxIndex]['class_id'] = classId;
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              )
            ],
          ),
        );
      }
    );
  }

  Rect _yoloToRect(Map<String, dynamic> yolo, double imgW, double imgH) {
    double xC = yolo['x_c_norm'] * imgW;
    double yC = yolo['y_c_norm'] * imgH;
    double w = yolo['w_norm'] * imgW;
    double h = yolo['h_norm'] * imgH;
    return Rect.fromCenter(center: Offset(xC, yC), width: w, height: h);
  }

  Map<String, dynamic> _rectToYolo(Rect rect, double imgW, double imgH, int classId) {
    double xC = rect.center.dx / imgW;
    double yC = rect.center.dy / imgH;
    double w = rect.width / imgW;
    double h = rect.height / imgH;
    return {
      'class_id': classId,
      'x_c_norm': xC.clamp(0.0, 1.0),
      'y_c_norm': yC.clamp(0.0, 1.0),
      'w_norm': w.clamp(0.0, 1.0),
      'h_norm': h.clamp(0.0, 1.0),
    };
  }

  void _onPanStart(DragStartDetails details, BoxConstraints constraints) {
    if (_imageWidth == 0 || _imageHeight == 0) return;
    
    final double scaleX = constraints.maxWidth / _imageWidth;
    final double scaleY = constraints.maxHeight / _imageHeight;
    final double scale = scaleX < scaleY ? scaleX : scaleY;
    
    final double offsetX = (constraints.maxWidth - _imageWidth * scale) / 2;
    final double offsetY = (constraints.maxHeight - _imageHeight * scale) / 2;

    // Hit test in screen pixels
    final Offset screenTap = details.localPosition;
    
    int? hitIndex;
    bool isCorner = false;
    
    for (int i = _labels.length - 1; i >= 0; i--) {
      final yolo = _labels[i];
      double xC = yolo['x_c_norm'] * _imageWidth;
      double yC = yolo['y_c_norm'] * _imageHeight;
      double w = yolo['w_norm'] * _imageWidth;
      double h = yolo['h_norm'] * _imageHeight;
      
      final left = (xC - w / 2) * scale + offsetX;
      final top = (yC - h / 2) * scale + offsetY;
      final right = (xC + w / 2) * scale + offsetX;
      final bottom = (yC + h / 2) * scale + offsetY;
      
      final screenRect = Rect.fromLTRB(left, top, right, bottom);
      
      // 80x80 screen pixels hit area for the corner
      final cornerRect = Rect.fromCenter(center: screenRect.bottomRight, width: 80, height: 80);
      if (cornerRect.contains(screenTap)) {
        hitIndex = i;
        isCorner = true;
        break;
      }
      
      if (screenRect.contains(screenTap)) {
        hitIndex = i;
        break;
      }
    }

    // Convert tap to intrinsic image coordinates for drag delta calculations
    final dx = (details.localPosition.dx - offsetX) / scale;
    final dy = (details.localPosition.dy - offsetY) / scale;
    final tapPoint = Offset(dx, dy);

    setState(() {
      if (hitIndex != null) {
        _selectedBoxIndex = hitIndex;
        if (isCorner) {
          _isResizing = true;
        } else {
          _isMoving = true;
        }
      } else {
        _selectedBoxIndex = null;
        _isCreating = true;
      }
      _dragStart = tapPoint;
      _dragEnd = tapPoint;
    });
  }

  void _onPanUpdate(DragUpdateDetails details, BoxConstraints constraints) {
    if (_imageWidth == 0 || _imageHeight == 0 || _dragStart == null) return;
    
    final double scaleX = constraints.maxWidth / _imageWidth;
    final double scaleY = constraints.maxHeight / _imageHeight;
    final double scale = scaleX < scaleY ? scaleX : scaleY;
    
    final double offsetX = (constraints.maxWidth - _imageWidth * scale) / 2;
    final double offsetY = (constraints.maxHeight - _imageHeight * scale) / 2;

    final dx = (details.localPosition.dx - offsetX) / scale;
    final dy = (details.localPosition.dy - offsetY) / scale;
    final currentPoint = Offset(dx.clamp(0.0, _imageWidth), dy.clamp(0.0, _imageHeight));

    setState(() {
      _dragEnd = currentPoint;

      if (_selectedBoxIndex != null && (_isMoving || _isResizing)) {
        final box = _labels[_selectedBoxIndex!];
        Rect rect = _yoloToRect(box, _imageWidth, _imageHeight);
        
        final deltaX = currentPoint.dx - _dragStart!.dx;
        final deltaY = currentPoint.dy - _dragStart!.dy;

        if (_isMoving) {
          rect = rect.translate(deltaX, deltaY);
        } else if (_isResizing) {
          double newRight = rect.right + deltaX;
          double newBottom = rect.bottom + deltaY;
          
          if (newRight - rect.left < 20) newRight = rect.left + 20;
          if (newBottom - rect.top < 20) newBottom = rect.top + 20;
          
          rect = Rect.fromLTRB(rect.left, rect.top, newRight, newBottom);
        }

        _labels[_selectedBoxIndex!] = _rectToYolo(rect, _imageWidth, _imageHeight, box['class_id']);
        _dragStart = currentPoint;
      }
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isCreating && _dragStart != null && _dragEnd != null) {
      final rect = Rect.fromPoints(_dragStart!, _dragEnd!);
      if (rect.width > 10 && rect.height > 10) {
        int defaultClassId = widget.classes.isNotEmpty ? widget.classes.keys.first : 0;
        setState(() {
          _labels.add(_rectToYolo(rect, _imageWidth, _imageHeight, defaultClassId));
          _selectedBoxIndex = _labels.length - 1;
        });
      }
    }
    setState(() {
      _isResizing = false;
      _isMoving = false;
      _isCreating = false;
      _dragStart = null;
      _dragEnd = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      appBar: AppBar(
        title: const Text('Edit Bounding Box', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        backgroundColor: const Color(0xFFCDDC39),
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.black, width: 3),
                      boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(4, 4))],
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onPanStart: (d) => _onPanStart(d, constraints),
                          onPanUpdate: (d) => _onPanUpdate(d, constraints),
                          onPanEnd: _onPanEnd,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image(
                                image: _imageProvider,
                                fit: BoxFit.contain,
                              ),
                              CustomPaint(
                                painter: LocalInteractiveBoundingBoxPainter(
                                  labels: _labels,
                                  classes: widget.classes,
                                  imageWidth: _imageWidth,
                                  imageHeight: _imageHeight,
                                  selectedIndex: _selectedBoxIndex,
                                  dragStart: _isCreating ? _dragStart : null,
                                  dragEnd: _isCreating ? _dragEnd : null,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    ),
                  ),
                ),
              ),
              
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: const Border(top: BorderSide(color: Colors.black, width: 3)),
                ),
                child: Column(
                  children: [
                    if (_selectedBoxIndex != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: NeoButton(
                              text: 'Ubah Label',
                              onPressed: () => _showClassSelector(_selectedBoxIndex!),
                              backgroundColor: Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: NeoButton(
                              text: 'Hapus Kotak',
                              onPressed: () {
                                setState(() {
                                  _labels.removeAt(_selectedBoxIndex!);
                                  _selectedBoxIndex = null;
                                });
                              },
                              backgroundColor: Colors.red,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ] else ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16.0),
                        child: Text('Tarik (drag) di gambar untuk menambah kotak, atau tap kotak yang ada.',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                    NeoButton(
                      text: 'SIMPAN & KEMBALI',
                      onPressed: () {
                        Navigator.pop(context, _labels);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

class LocalInteractiveBoundingBoxPainter extends CustomPainter {
  final List<dynamic> labels;
  final Map<int, String> classes;
  final double imageWidth;
  final double imageHeight;
  final int? selectedIndex;
  final Offset? dragStart;
  final Offset? dragEnd;

  LocalInteractiveBoundingBoxPainter({
    required this.labels,
    required this.classes,
    required this.imageWidth,
    required this.imageHeight,
    required this.selectedIndex,
    this.dragStart,
    this.dragEnd,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth == 0 || imageHeight == 0) return;

    final double scaleX = size.width / imageWidth;
    final double scaleY = size.height / imageHeight;
    final double scale = scaleX < scaleY ? scaleX : scaleY;
    
    final double offsetX = (size.width - imageWidth * scale) / 2;
    final double offsetY = (size.height - imageHeight * scale) / 2;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (int i = 0; i < labels.length; i++) {
      final label = labels[i];
      final isSelected = i == selectedIndex;
      
      double xC = label['x_c_norm'] * imageWidth;
      double yC = label['y_c_norm'] * imageHeight;
      double w = label['w_norm'] * imageWidth;
      double h = label['h_norm'] * imageHeight;
      
      final left = (xC - w / 2) * scale + offsetX;
      final top = (yC - h / 2) * scale + offsetY;
      final right = (xC + w / 2) * scale + offsetX;
      final bottom = (yC + h / 2) * scale + offsetY;
      
      final rect = Rect.fromLTRB(left, top, right, bottom);

      final paint = Paint()
        ..color = isSelected ? Colors.orange : const Color(0xFF4CAF50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 4.0 : 3.0;

      canvas.drawRect(rect, paint);
      
      if (isSelected) {
        final handlePaint = Paint()..color = Colors.orange..style = PaintingStyle.fill;
        canvas.drawCircle(rect.bottomRight, 10, handlePaint);
        canvas.drawCircle(rect.bottomRight, 10, Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=2);
      }

      final className = classes[label['class_id']] ?? 'Unknown';
      textPainter.text = TextSpan(
        text: ' $className ',
        style: TextStyle(
          color: Colors.black,
          backgroundColor: isSelected ? Colors.orange : const Color(0xFF4CAF50),
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      );
      
      textPainter.layout();
      final textTop = top - textPainter.height > 0 ? top - textPainter.height : top;
      final textRect = Rect.fromLTWH(left, textTop, textPainter.width, textPainter.height);
      
      canvas.drawRect(textRect, Paint()..color = isSelected ? Colors.orange : const Color(0xFF4CAF50)..style = PaintingStyle.fill);
      canvas.drawRect(textRect, Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 2.0);
      
      textPainter.paint(canvas, Offset(left, textTop));
    }

    if (dragStart != null && dragEnd != null) {
      final startX = dragStart!.dx * scale + offsetX;
      final startY = dragStart!.dy * scale + offsetY;
      final endX = dragEnd!.dx * scale + offsetX;
      final endY = dragEnd!.dy * scale + offsetY;
      
      final rect = Rect.fromPoints(Offset(startX, startY), Offset(endX, endY));
      canvas.drawRect(rect, Paint()..color=Colors.blue..style=PaintingStyle.stroke..strokeWidth=2.0);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
