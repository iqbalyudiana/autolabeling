import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/widgets/neo_components.dart';
import '../../core/network/api_service.dart';
import 'directory_items_page.dart';

class DatasetPage extends StatefulWidget {
  const DatasetPage({Key? key}) : super(key: key);

  @override
  State<DatasetPage> createState() => _DatasetPageState();
}

class _DatasetPageState extends State<DatasetPage> {
  List<dynamic> _directories = [];
  List<dynamic> _filteredDirectories = [];
  String _username = '';
  bool _isLoading = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUsernameAndData();
  }

  Future<void> _loadUsernameAndData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _username = prefs.getString('username') ?? '';
    });
    if (_username.isNotEmpty) {
      _fetchDirectories();
    }
  }

  Future<void> _fetchDirectories() async {
    setState(() {
      _isLoading = true;
    });
    
    final data = await ApiService.fetchDirectories(_username);
    
    setState(() {
      _directories = data ?? [];
      _filterData(_searchQuery);
      _isLoading = false;
    });
  }

  void _filterData(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredDirectories = List.from(_directories);
      } else {
        _filteredDirectories = _directories.where((item) {
          final name = item['name'].toString().toLowerCase();
          return name.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  Future<void> _createNewDirectory() async {
    final TextEditingController nameController = TextEditingController();
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFF5FFF5),
        title: const Text('Buat Folder Baru', style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: 'Nama Folder (Misal: Botol Plastik)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          NeoButton(
            text: 'Simpan',
            onPressed: () {
              if (nameController.text.isNotEmpty) {
                Navigator.pop(context, nameController.text);
              }
            },
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      setState(() => _isLoading = true);
      final success = await ApiService.createDirectory(result, _username);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Folder berhasil dibuat!')));
        _fetchDirectories();
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal membuat folder.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFFCDDC39),
        onPressed: _createNewDirectory,
        child: const Icon(Icons.create_new_folder, color: Colors.black),
      ),
      body: Column(
        children: [
          // Header / Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: NeoTextField(
                    controller: _searchController,
                    hintText: 'Cari nama folder...',
                    icon: Icons.search,
                    onChanged: _filterData,
                  ),
                ),
              ],
            ),
          ),
          
          // Data List
          Expanded(
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : _filteredDirectories.isEmpty
                    ? const Center(child: Text('Belum ada folder dataset. Klik tombol + untuk membuat.'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(16.0),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 1,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                        ),
                        itemCount: _filteredDirectories.length,
                        itemBuilder: (context, index) {
                          final item = _filteredDirectories[index];
                          
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => DirectoryItemsPage(directory: item),
                                ),
                              ).then((_) => _fetchDirectories()); // Refresh count on back
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(color: Colors.black, width: 3),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: const [BoxShadow(color: Colors.black, offset: Offset(4, 4))],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.folder, size: 60, color: Color(0xFFCDDC39)),
                                  const SizedBox(height: 8),
                                  Text(
                                    item['name'] ?? 'Unknown',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${item['dataset_count'] ?? 0} item',
                                    style: TextStyle(color: Colors.grey[700]),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
