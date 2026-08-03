import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/api_service.dart';
import '../../core/widgets/neo_components.dart';

class LabelValidationPagerPage extends StatefulWidget {
  final List<dynamic> datasets;
  final int initialIndex;

  const LabelValidationPagerPage({
    Key? key,
    required this.datasets,
    required this.initialIndex,
  }) : super(key: key);

  @override
  State<LabelValidationPagerPage> createState() => _LabelValidationPagerPageState();
}

class _LabelValidationPagerPageState extends State<LabelValidationPagerPage> {
  late PageController _pageController;
  bool _anyChanged = false;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, _anyChanged);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black, // Latar belakang saat menggeser
        body: PageView.builder(
          controller: _pageController,
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          itemCount: widget.datasets.length,
          itemBuilder: (context, index) {
            return LabelValidationPage(
              dataset: widget.datasets[index],
              onSaved: () {
                _anyChanged = true;
              },
              isPaged: true,
              currentIndex: _currentIndex,
              totalCount: widget.datasets.length,
            );
          },
        ),
      ),
    );
  }
}

class LabelValidationPage extends StatefulWidget {
  final Map<String, dynamic> dataset;
  final VoidCallback? onSaved;
  final bool isPaged;
  final int? currentIndex;
  final int? totalCount;

  const LabelValidationPage({
    Key? key, 
    required this.dataset,
    this.onSaved,
    this.isPaged = false,
    this.currentIndex,
    this.totalCount,
  }) : super(key: key);

  @override
  State<LabelValidationPage> createState() => _LabelValidationPageState();
}

class _LabelValidationPageState extends State<LabelValidationPage> {
  bool _isLoading = true;
  List<dynamic> _labels = [];
  Map<int, String> _classes = {};
  int? _selectedBoxIndex;
  
  double _imageWidth = 0;
  double _imageHeight = 0;
  ImageProvider? _imageProvider;

  // Variables for dragging/resizing
  Offset? _dragStart;
  Offset? _dragEnd;
  bool _isResizing = false;
  bool _isMoving = false;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    // Load Classes
    final classesData = await ApiService.fetchClasses();
    if (classesData != null && classesData['classes'] != null) {
      final clsMap = classesData['classes'] as Map;
      _classes = clsMap.map((key, value) => MapEntry(int.parse(key.toString()), value.toString()));
    }

    // Load Labels
    final labels = await ApiService.fetchDatasetLabels(widget.dataset['id']);
    if (labels != null) {
      _labels = labels;
    }

    // Load Image to get dimensions
    final imageUrl = '${ApiService.baseUrl}/${widget.dataset["image_path"]}';
    _imageProvider = NetworkImage(imageUrl);
    
    final ImageStream stream = _imageProvider!.resolve(const ImageConfiguration());
    final Completer<void> completer = Completer<void>();
    stream.addListener(ImageStreamListener((ImageInfo info, bool _) {
      setState(() {
        _imageWidth = info.image.width.toDouble();
        _imageHeight = info.image.height.toDouble();
      });
      if (!completer.isCompleted) completer.complete();
    }, onError: (dynamic error, StackTrace? stackTrace) {
      if (!completer.isCompleted) completer.complete();
    }));
    await completer.future;

    setState(() => _isLoading = false);
  }

  Future<void> _saveRevisions() async {
    setState(() => _isLoading = true);
    
    // Determine new overall class (from the first bounding box or empty)
    String newClassName = "Tidak Ada Deteksi";
    if (_labels.isNotEmpty) {
      final firstLabelId = _labels[0]['class_id'];
      newClassName = _classes[firstLabelId] ?? "Unknown";
    }

    final success = await ApiService.updateDatasetLabels(
      widget.dataset['id'], 
      _labels, 
      newClassName
    );

    setState(() => _isLoading = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Revisi berhasil disimpan!')),
      );
      if (widget.onSaved != null) {
        widget.onSaved!();
      } else {
        Navigator.pop(context, true);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan revisi.')),
      );
    }
  }

  void _showClassSelector(int boxIndex) {
    if (_classes.isEmpty) return;
    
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
                  itemCount: _classes.length,
                  itemBuilder: (context, index) {
                    final classId = _classes.keys.elementAt(index);
                    final className = _classes[classId]!;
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

  // Utility to convert YOLO (x_c_norm, y_c_norm, w_norm, h_norm) to Rect (pixels)
  Rect _yoloToRect(Map<String, dynamic> yolo, double imgW, double imgH) {
    double xC = yolo['x_c_norm'] * imgW;
    double yC = yolo['y_c_norm'] * imgH;
    double w = yolo['w_norm'] * imgW;
    double h = yolo['h_norm'] * imgH;
    return Rect.fromCenter(center: Offset(xC, yC), width: w, height: h);
  }

  // Utility to convert Rect (pixels) to YOLO format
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
    
    final renderBox = context.findRenderObject() as RenderBox?;
    // We assume the image fits inside constraints with BoxFit.contain
    final double scaleX = constraints.maxWidth / _imageWidth;
    final double scaleY = constraints.maxHeight / _imageHeight;
    final double scale = scaleX < scaleY ? scaleX : scaleY;
    
    final double offsetX = (constraints.maxWidth - _imageWidth * scale) / 2;
    final double offsetY = (constraints.maxHeight - _imageHeight * scale) / 2;

    // Hit test in screen pixels
    final Offset screenTap = details.localPosition;
    
    // Check if tapping on an existing box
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

        // Apply back to label
        _labels[_selectedBoxIndex!] = _rectToYolo(rect, _imageWidth, _imageHeight, box['class_id']);
        _dragStart = currentPoint;
      }
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isCreating && _dragStart != null && _dragEnd != null) {
      final rect = Rect.fromPoints(_dragStart!, _dragEnd!);
      if (rect.width > 10 && rect.height > 10) {
        // Create new label
        int defaultClassId = _classes.isNotEmpty ? _classes.keys.first : 0;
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
        title: const Text('Validasi Label', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        backgroundColor: const Color(0xFFCDDC39),
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        leading: widget.isPaged ? null : IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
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
                              if (_imageProvider != null)
                                Image(
                                  image: _imageProvider!,
                                  fit: BoxFit.contain,
                                ),
                              CustomPaint(
                                painter: InteractiveBoundingBoxPainter(
                                  labels: _labels,
                                  classes: _classes,
                                  imageWidth: _imageWidth,
                                  imageHeight: _imageHeight,
                                  selectedIndex: _selectedBoxIndex,
                                  dragStart: _isCreating ? _dragStart : null,
                                  dragEnd: _isCreating ? _dragEnd : null,
                                ),
                              ),
                              if (widget.isPaged && widget.currentIndex != null && widget.totalCount != null && widget.totalCount! > 1)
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
                                        '${widget.currentIndex! + 1} / ${widget.totalCount}',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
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
              
              // Controls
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
                      text: 'SIMPAN REVISI',
                      onPressed: _saveRevisions,
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

class InteractiveBoundingBoxPainter extends CustomPainter {
  final List<dynamic> labels;
  final Map<int, String> classes;
  final double imageWidth;
  final double imageHeight;
  final int? selectedIndex;
  final Offset? dragStart;
  final Offset? dragEnd;

  InteractiveBoundingBoxPainter({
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
      
      // Draw resize handle if selected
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

    // Draw creating box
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
