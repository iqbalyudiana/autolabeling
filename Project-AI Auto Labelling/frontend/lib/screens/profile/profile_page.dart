import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../core/widgets/neo_components.dart';
import '../../core/network/api_service.dart';
import '../../screens/auth/login_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _username = '';
  String _profilePhotoUrl = '';
  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _newUsernameController = TextEditingController();
  bool _isLoading = false;
  
  // Dummy states
  bool _isDarkMode = false;
  String _selectedLanguage = 'Indonesia';

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final uname = prefs.getString('username') ?? 'Pengguna';
    
    setState(() {
      _username = uname;
    });

    final profile = await ApiService.fetchProfile(uname);
    if (profile != null && mounted) {
      setState(() {
        _profilePhotoUrl = profile['profile_photo'] ?? '';
      });
    }
  }

  Future<void> _changeUsername() async {
    final newUname = _newUsernameController.text.trim();
    if (newUname.isEmpty || newUname == _username) return;

    setState(() => _isLoading = true);
    final success = await ApiService.updateUsername(_username, newUname);
    setState(() => _isLoading = false);

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Username berhasil diubah! Silakan login ulang.'), backgroundColor: Colors.green),
      );
      _logout();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal! Username mungkin sudah digunakan orang lain.'), backgroundColor: Colors.red),
      );
    }
  }

  void _showChangeUsernameDialog() {
    _newUsernameController.text = _username;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Ubah Username', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFFF5FFF5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
            side: const BorderSide(color: Colors.black, width: 3),
          ),
          content: NeoTextField(
            controller: _newUsernameController,
            hintText: 'Username Baru',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.black)),
            ),
            NeoButton(
              text: 'Simpan',
              onPressed: () {
                Navigator.pop(context);
                _changeUsername();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _changePassword() async {
    if (_oldPasswordController.text.isEmpty || _newPasswordController.text.isEmpty) {
      return;
    }

    setState(() => _isLoading = true);
    final success = await ApiService.changePassword(
      _username,
      _oldPasswordController.text,
      _newPasswordController.text,
    );
    setState(() => _isLoading = false);

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password berhasil diubah!'),
          backgroundColor: Colors.green,
        ),
      );
      _oldPasswordController.clear();
      _newPasswordController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengubah password. Pastikan password lama benar.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
      (Route<dynamic> route) => false, // Menghapus semua riwayat halaman
    );
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Ubah Password', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFFF5FFF5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
            side: const BorderSide(color: Colors.black, width: 3),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeoTextField(
                controller: _oldPasswordController,
                hintText: 'Password Lama',
                obscureText: true,
              ),
              const SizedBox(height: 16),
              NeoTextField(
                controller: _newPasswordController,
                hintText: 'Password Baru',
                obscureText: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.black)),
            ),
            NeoButton(
              text: 'Simpan',
              onPressed: () {
                Navigator.pop(context);
                _changePassword();
              },
            ),
          ],
        );
      },
    );
  }

  void _showDummyLanguageDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Pilih Bahasa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Indonesia'),
                leading: Radio<String>(
                  value: 'Indonesia',
                  groupValue: _selectedLanguage,
                  onChanged: (val) {
                    setState(() => _selectedLanguage = val!);
                    Navigator.pop(context);
                  },
                ),
              ),
              ListTile(
                title: const Text('English'),
                leading: Radio<String>(
                  value: 'English',
                  groupValue: _selectedLanguage,
                  onChanged: (val) {
                    setState(() => _selectedLanguage = val!);
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _uploadPhoto() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mengunggah foto...')),
      );
      
      final url = await ApiService.uploadProfilePhoto(_username, File(image.path));
      if (url != null && mounted) {
        setState(() {
          _profilePhotoUrl = url;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto profil berhasil diubah!'), backgroundColor: Colors.green),
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal mengunggah foto profil!'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // PROFILE HEADER
            NeoCard(
              child: Column(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.black12,
                        backgroundImage: _profilePhotoUrl.isNotEmpty 
                          ? NetworkImage('${ApiService.baseUrl}/avatars/$_profilePhotoUrl')
                          : null,
                        child: _profilePhotoUrl.isEmpty 
                          ? const Icon(Icons.person, size: 60, color: Colors.black54)
                          : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _uploadPhoto,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD700),
                              border: Border.all(color: Colors.black, width: 2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt, size: 20, color: Colors.black),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _username,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            // SETTINGS MENU
            const Text('Pengaturan', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            NeoCard(
              padding: const EdgeInsets.all(0),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person, color: Colors.black),
                    title: const Text('Ubah Username', style: TextStyle(fontWeight: FontWeight.bold)),
                    trailing: const Icon(Icons.chevron_right, color: Colors.black),
                    onTap: _showChangeUsernameDialog,
                  ),
                  const Divider(height: 1, color: Colors.black, thickness: 2),
                  ListTile(
                    leading: const Icon(Icons.lock, color: Colors.black),
                    title: const Text('Ubah Password', style: TextStyle(fontWeight: FontWeight.bold)),
                    trailing: const Icon(Icons.chevron_right, color: Colors.black),
                    onTap: _showChangePasswordDialog,
                  ),
                  const Divider(height: 1, color: Colors.black, thickness: 2),
                  ListTile(
                    leading: const Icon(Icons.language, color: Colors.black),
                    title: const Text('Bahasa', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(_selectedLanguage),
                    trailing: const Icon(Icons.chevron_right, color: Colors.black),
                    onTap: _showDummyLanguageDialog,
                  ),
                  const Divider(height: 1, color: Colors.black, thickness: 2),
                  SwitchListTile(
                    secondary: const Icon(Icons.dark_mode, color: Colors.black),
                    title: const Text('Mode Gelap', style: TextStyle(fontWeight: FontWeight.bold)),
                    value: _isDarkMode,
                    onChanged: (val) {
                      setState(() => _isDarkMode = val);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(val ? 'Mode Gelap Aktif (Dummy)' : 'Mode Terang Aktif (Dummy)')),
                      );
                    },
                    activeColor: const Color(0xFF4CAF50),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            // LOGOUT BUTTON
            NeoButton(
              text: 'Keluar (Logout)',
              onPressed: _logout,
              backgroundColor: const Color(0xFFFF5252),
              textColor: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}
