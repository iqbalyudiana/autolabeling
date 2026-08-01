import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../../core/widgets/neo_components.dart';
import '../../core/network/api_service.dart';
import '../navigation/main_navigation.dart';

class OnboardingPage extends StatefulWidget {
  final String username;
  const OnboardingPage({Key? key, required this.username}) : super(key: key);

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  
  // Slide 2 variables
  String _profilePhotoUrl = '';
  bool _isUploadingPhoto = false;

  // Slide 3 variables
  final TextEditingController _dirController = TextEditingController();
  bool _isCreatingDir = false;

  @override
  void dispose() {
    _pageController.dispose();
    _dirController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < 2) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn);
    }
  }

  Future<void> _uploadPhoto() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      setState(() => _isUploadingPhoto = true);
      final url = await ApiService.uploadProfilePhoto(widget.username, File(image.path));
      setState(() => _isUploadingPhoto = false);
      
      if (url != null && mounted) {
        setState(() {
          _profilePhotoUrl = url;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto profil berhasil diunggah!'), backgroundColor: Colors.green),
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

  Future<void> _finishOnboarding() async {
    final dirName = _dirController.text.trim();
    if (dirName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama direktori tidak boleh kosong!'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isCreatingDir = true);
    final success = await ApiService.createDirectory(dirName, widget.username);
    setState(() => _isCreatingDir = false);

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Berhasil! Selamat datang di Aplikasi.'), backgroundColor: Colors.green),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const MainNavigation()),
        (route) => false,
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuat direktori!'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FFF5),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(), // Prevent manual swipe to enforce step-by-step
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                children: [
                  _buildSlide1(),
                  _buildSlide2(),
                  _buildSlide3(),
                ],
              ),
            ),
            _buildBottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide1() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.auto_awesome, size: 100, color: Colors.orange),
          const SizedBox(height: 32),
          const Text(
            'Selamat Datang di\nAI Auto Labelling!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'Bangun dataset gambar dengan cepat menggunakan teknologi kecerdasan buatan. Ambil gambar, validasi, dan export!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  Widget _buildSlide2() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Unggah Foto Profil',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'Personalisasi akun Anda dengan menambahkan foto profil. (Opsional)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black87),
          ),
          const SizedBox(height: 48),
          Stack(
            alignment: Alignment.center,
            children: [
              CircleAvatar(
                radius: 80,
                backgroundColor: Colors.black12,
                backgroundImage: _profilePhotoUrl.isNotEmpty 
                  ? NetworkImage('${ApiService.baseUrl}/avatars/$_profilePhotoUrl')
                  : null,
                child: _profilePhotoUrl.isEmpty 
                  ? const Icon(Icons.person, size: 100, color: Colors.black54)
                  : null,
              ),
              if (_isUploadingPhoto)
                const CircularProgressIndicator(color: Colors.green),
            ],
          ),
          const SizedBox(height: 32),
          NeoButton(
            text: 'Pilih Foto dari Galeri',
            onPressed: _uploadPhoto,
            backgroundColor: Colors.blue,
            textColor: Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildSlide3() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Buat Direktori Awal',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'Anda membutuhkan setidaknya satu folder (direktori) untuk menyimpan dataset gambar Anda pertama kali.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black87),
          ),
          const SizedBox(height: 48),
          NeoCard(
            child: Column(
              children: [
                const Text('Nama Folder Baru', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                NeoTextField(
                  controller: _dirController,
                  hintText: 'Misal: Sampah Organik',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Indicator dots
          Row(
            children: List.generate(3, (index) => Container(
              margin: const EdgeInsets.only(right: 8),
              height: 12,
              width: _currentPage == index ? 24 : 12,
              decoration: BoxDecoration(
                color: _currentPage == index ? Colors.black : Colors.black26,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.black, width: 2),
              ),
            )),
          ),
          
          // Action button
          if (_currentPage < 2)
            NeoButton(
              text: 'Lanjut',
              onPressed: _nextPage,
              backgroundColor: Colors.yellow,
            )
          else
            _isCreatingDir
                ? const CircularProgressIndicator(color: Colors.green)
                : NeoButton(
                    text: 'Mulai!',
                    onPressed: _finishOnboarding,
                    backgroundColor: Colors.green,
                    textColor: Colors.white,
                  ),
        ],
      ),
    );
  }
}
