import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiService {
  // TODO: Ganti IP ini dengan IP komputer lokal Anda di jaringan WiFi/Hotspot
  // Contoh: 'http://192.168.1.10:8000'
  // Jika Anda mencoba menggunakan Emulator Android, biarkan menggunakan '10.0.2.2'
  static const String baseUrl = 'http://192.168.43.248:8000';

  static Future<Map<String, dynamic>?> uploadImage(File imageFile) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/predict'),
      );

      request.files.add(
        await http.MultipartFile.fromPath('file', imageFile.path),
      );

      var response = await request.send();

      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        return json.decode(responseData);
      } else {
        print('Server Error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Exception during API request: $e');
      return null;
    }
  }

  // ---- MANAJEMEN DATASET ----

  // Fungsi untuk upload gambar dataset
  static Future<Map<String, dynamic>?> uploadDataset(
    File imageFile,
    String username,
    int directoryId, {
    String? labelsJson,
    String? newClassName,
  }) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/dataset/upload'),
    );
    request.fields['username'] = username;
    request.fields['directory_id'] = directoryId.toString();

    if (labelsJson != null) {
      request.fields['labels'] = labelsJson;
    }
    if (newClassName != null) {
      request.fields['new_class_name'] = newClassName;
    }

    var pic = await http.MultipartFile.fromPath('file', imageFile.path);
    request.files.add(pic);

    try {
      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        return jsonDecode(responseData);
      } else {
        print('Upload Dataset Error: $responseData');
        return null;
      }
    } catch (e) {
      print('Upload Dataset Exception: $e');
      return null;
    }
  }

  // Fungsi untuk mengambil daftar dataset berdasarkan directoryId
  static Future<List<dynamic>?> fetchDatasets({
    int? directoryId,
    String? username,
  }) async {
    try {
      String query = '';
      if (directoryId != null) {
        query = '?directory_id=$directoryId';
      } else if (username != null) {
        query = '?username=$username';
      }
      final response = await http.get(Uri.parse('$baseUrl/dataset$query'));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['datasets'];
      }
      return null;
    } catch (e) {
      print('Fetch Datasets Exception: $e');
      return null;
    }
  }

  // Fungsi untuk menghapus dataset
  static Future<bool> deleteDataset(int datasetId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/dataset/$datasetId'),
      );
      if (response.statusCode == 200) {
        return true;
      }
      return false;
    } catch (e) {
      print('Delete Dataset Exception: $e');
      return false;
    }
  }

  static Future<bool> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        body: {'username': username, 'password': password},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Login error: $e');
      return false;
    }
  }

  static Future<bool> register(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/register'),
        body: {'username': username, 'password': password},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Register error: $e');
      return false;
    }
  }

  static Future<bool> changePassword(
    String username,
    String oldPassword,
    String newPassword,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/change-password'),
        body: {
          'username': username,
          'old_password': oldPassword,
          'new_password': newPassword,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Change password error: $e');
      return false;
    }
  }

  // ---- FUNGSI VALIDASI LABEL ----

  // Fungsi untuk mengambil daftar class
  static Future<Map<String, dynamic>?> fetchClasses() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/classes'));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (e) {
      print('Fetch Classes Exception: $e');
      return null;
    }
  }

  // Fungsi untuk mengambil label (bounding box) dataset
  static Future<List<dynamic>?> fetchDatasetLabels(int datasetId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/dataset/$datasetId/labels'),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['labels'];
      }
      return null;
    } catch (e) {
      print('Fetch Dataset Labels Exception: $e');
      return null;
    }
  }

  // Fungsi untuk mengupdate label (bounding box) dataset
  static Future<bool> updateDatasetLabels(
    int datasetId,
    List<dynamic> labels,
    String newClassName,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/dataset/$datasetId/labels'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'labels': labels, 'new_class_name': newClassName}),
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Update Dataset Labels Exception: $e');
      return false;
    }
  }

  // ---- FUNGSI DIREKTORI ----

  static Future<bool> createDirectory(String name, String username) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/directory'),
        body: {'name': name, 'username': username},
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Create Directory error: $e');
      return false;
    }
  }

  static Future<List<dynamic>?> fetchDirectories(String username) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/directory?username=$username'),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['directories'];
      }
      return null;
    } catch (e) {
      print('Fetch Directories Exception: $e');
      return null;
    }
  }

  // ---- FUNGSI EXPORT ----

  static Future<String?> exportDataset({
    required String username,
    required int directoryId,
    required String directoryName,
    required String exportType,
    required double trainRatio,
    required double valRatio,
    required Map<String, dynamic> augmentations,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/dataset/export'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'directory_id': directoryId,
          'directory_name': directoryName,
          'export_type': exportType,
          'train_ratio': trainRatio,
          'val_ratio': valRatio,
          'augmentations': augmentations,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['download_url']; // This will be e.g. "/datasets/exports/username/dir_id.zip"
      }
      return null;
    } catch (e) {
      print('Export Dataset Exception: $e');
      return null;
    }
  }

  // ---- FUNGSI DASHBOARD STATS ----

  static Future<Map<String, dynamic>?> fetchStats(String username) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/stats?username=$username'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (e) {
      print('Fetch Stats Exception: $e');
      return null;
    }
  }

  // ---- FUNGSI PROFIL & PENGGUNA ----

  static Future<Map<String, dynamic>?> fetchProfile(String username) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/user/profile?username=$username'),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (e) {
      print('Fetch Profile Exception: $e');
      return null;
    }
  }

  static Future<bool> updateUsername(
    String oldUsername,
    String newUsername,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/user/update_username'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'old_username': oldUsername,
          'new_username': newUsername,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print('Update Username Exception: $e');
      return false;
    }
  }

  static Future<String?> uploadProfilePhoto(String username, File image) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/user/upload_photo'),
      );
      request.fields['username'] = username;
      request.files.add(await http.MultipartFile.fromPath('file', image.path));
      var response = await request.send();
      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        var json = jsonDecode(responseData);
        return json['photo_url'];
      }
      return null;
    } catch (e) {
      print('Upload Profile Photo Exception: $e');
      return null;
    }
  }
}
