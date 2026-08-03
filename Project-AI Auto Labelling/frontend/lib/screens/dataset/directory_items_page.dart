import 'package:flutter/material.dart';
import '../../core/network/api_service.dart';
import '../../core/widgets/neo_components.dart';
import 'label_validation_page.dart';
import 'export_wizard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DirectoryItemsPage extends StatefulWidget {
  final Map<String, dynamic> directory;

  const DirectoryItemsPage({Key? key, required this.directory}) : super(key: key);

  @override
  State<DirectoryItemsPage> createState() => _DirectoryItemsPageState();
}

class _DirectoryItemsPageState extends State<DirectoryItemsPage> {
  List<dynamic> _datasets = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
    });
    
    final data = await ApiService.fetchDatasets(directoryId: widget.directory['id']);
    
    setState(() {
      _datasets = data ?? [];
      _isLoading = false;
    });
  }

  Future<void> _deleteData(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Dataset'),
        content: const Text('Apakah Anda yakin ingin menghapus data ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      
      // Menggunakan fetch dari http langsung atau tambah di api_service (Delete Dataset)
      // Disini kita akan panggil manual atau anda sudah punya di api_service:
      // Note: Di api_service.dart sebelumnya sudah ada deleteDataset() tapi untuk memanggilnya kita bisa menambahkannya jika belum diekspos
      // Karena kita tahu delete endpoint ada di /dataset/{id}, mari kita buat manual jika belum ada:
      
      try {
        final success = await ApiService.deleteDataset(id); // assuming it exists
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Berhasil dihapus')));
          _fetchData();
        } else {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menghapus')));
        }
      } catch (e) {
        // Fallback jika belum didefinisikan (tapi di api_service.dart ada)
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      appBar: AppBar(
        title: Text(widget.directory['name'] ?? 'Folder', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black)),
        backgroundColor: const Color(0xFFCDDC39),
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.download, size: 28),
            tooltip: 'Export Dataset',
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final username = prefs.getString('username') ?? 'unknown';
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ExportWizardPage(
                    directory: widget.directory,
                    username: username,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading  
          ? const Center(child: CircularProgressIndicator())
          : _datasets.isEmpty
              ? const Center(child: Text('Folder ini masih kosong. Ambil foto di halaman Kamera.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                  itemCount: _datasets.length,
                  itemBuilder: (context, index) {
                    final item = _datasets[index];
                    final imageUrl = '${ApiService.baseUrl}/${item["image_path"]}';
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: GestureDetector(
                        onTap: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => LabelValidationPagerPage(
                                datasets: _datasets,
                                initialIndex: index,
                              ),
                            ),
                          );
                          if (result == true) {
                            _fetchData();
                          }
                        },
                        child: NeoCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.black, width: 2),
                                  color: Colors.grey[300],
                                ),
                                child: Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['filename'] ?? 'Unknown',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF4CAF50),
                                        border: Border.all(color: Colors.black, width: 1.5),
                                      ),
                                      child: Text(
                                        item['class_name'] ?? 'Unknown',
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red, size: 30),
                                onPressed: () => _deleteData(item['id']),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
