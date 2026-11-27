import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'tflite_service.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint('Gagal inisialisasi kamera: $e');
  }
  runApp(const KlasifikasiArcaApp());
}

class KlasifikasiArcaApp extends StatelessWidget {
  const KlasifikasiArcaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Klasifikasi Arca',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF9F6F0), // Warm Parchment
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5D4037), // Warm Terracotta / Dark Wood
          primary: const Color(0xFF5D4037),
          secondary: const Color(0xFF8D6E63),
          surface: const Color(0xFFFFFDF9),
        ),
      ),
      home: const Beranda(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class Beranda extends StatefulWidget {
  const Beranda({super.key});

  @override
  State<Beranda> createState() => _BerandaState();
}

class _BerandaState extends State<Beranda> {
  File? _image;
  final ImagePicker _picker = ImagePicker();
  final TFLiteService _tfliteService = TFLiteService();

  // Variabel Kamera & Mode
  CameraController? _cameraController;
  bool _isRealTimeMode = false;
  bool _isProcessingFrame = false;
  int _lastFrameTime = 0;

  String _hasilPrediksi = '';
  double _nilaiKepercayaan = 0.0;
  bool _sedangMemproses = false;

  // String _kandidatPrediksi = '';
  // int _konsistensiPrediksi = 0;

  @override
  void initState() {
    super.initState();
    _tfliteService.loadModelAndLabels();
    _inisialisasiKamera();
  }

  void _inisialisasiKamera() {
    if (cameras.isEmpty) return;
    _cameraController = CameraController(
      cameras[0], 
      ResolutionPreset.medium, 
      enableAudio: false
    );
    _cameraController!.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  // --- LOGIKA ENSIKLOPEDIA DINAMIS ---
  Future<String> _dapatkanInfoDinamis(String namaArca) async {
    final List<ConnectivityResult> koneksi = await (Connectivity().checkConnectivity());
    if (koneksi.contains(ConnectivityResult.none)) {
      return _dapatkanInfoDefault(namaArca);
    }

    try {
      // PERHATIAN: Masukkan API Key Anda di bawah ini
      const apiKey = 'secret_key'; 
      final url = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-3.6-flash:generateContent?key=$apiKey');
      
      final prompt = 'Berikan satu fakta sejarah, filosofi, atau arsitektur yang menarik dan jarang diketahui publik tentang Arca $namaArca dari Indonesia. Tuliskan secara informatif, profesional, dan langsung ke intinya dalam maksimal 2 paragraf singkat.';

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "contents": [{
            "parts": [{"text": prompt}]
          }]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['candidates'][0]['content']['parts'][0]['text'] ?? _dapatkanInfoDefault(namaArca);
      } else {
        return _dapatkanInfoDefault(namaArca); 
      }
    } catch (e) {
      return _dapatkanInfoDefault(namaArca);
    }
  }

  String _dapatkanInfoDefault(String namaArca) {
    String labelLower = namaArca.toLowerCase();
    if (labelLower.contains('ganesha')) {
      return 'Arca Ganesha adalah dewa pengetahuan, kecerdasan, dan penyingkir segala rintangan. Ciri khasnya adalah kepala gajah dengan perut buncit, sering membawa mangkuk manisan, kapak, atau gadingnya yang patah.';
    } else if (labelLower.contains('durga')) {
      return 'Arca Durga Mahisasuramardini menggambarkan dewi pelindung yang sedang mengalahkan asura (iblis) berwujud kerbau. Biasanya digambarkan memiliki banyak lengan yang memegang berbagai senjata pemberian dewa-dewa lain.';
    } else if (labelLower.contains('agastya')) {
      return 'Arca Agastya (sering disebut Batara Guru di Jawa) adalah seorang resi suci yang menyebarkan ajaran Hindu. Ciri khasnya adalah tubuh yang tegap, perut buncit, memiliki janggut, dan membawa kendi air serta trisula.';
    } else {
      return 'Informasi detail mengenai arca sejarah ini belum tersedia di dalam database offline kami.';
    }
  }

  void _tampilkanInfoArca() {
    final futureInfo = _dapatkanInfoDinamis(_hasilPrediksi);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFDF9),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              left: 24,
              right: 24,
              top: 16,
            ),
            child: FutureBuilder<String>(
              future: futureInfo,
              builder: (context, snapshot) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle Bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD7CCC8),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Sejarah Arca $_hasilPrediksi', 
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF3E2723))
                    ),
                    const SizedBox(height: 14),
                    
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(28.0),
                          child: CircularProgressIndicator(color: Color(0xFF5D4037)),
                        )
                      )
                    else if (snapshot.hasError)
                      const Text('Gagal memuat informasi.', style: TextStyle(color: Colors.red))
                    else
                      Text(
                        snapshot.data ?? '', 
                        style: const TextStyle(fontSize: 15, height: 1.6, color: Color(0xFF4E342E))
                      ),
                      
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5D4037),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    )
                  ],
                );
              },
            ),
          ),
        );
      }
    );
  }
  // --- BATAS LOGIKA ENSIKLOPEDIA ---

  // --- LOGIKA PERALIHAN MODE ---
  void _toggleMode(bool isRealTime) {
    setState(() {
      _isRealTimeMode = isRealTime;
      _hasilPrediksi = '';
      _nilaiKepercayaan = 0.0;
    });

    if (isRealTime) {
      _mulaiStreamKamera();
    } else {
      _cameraController?.stopImageStream();
    }
  }

  void _mulaiStreamKamera() {
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      _cameraController!.startImageStream((CameraImage image) async {
        if (_isProcessingFrame) return;

        // Batasi hanya memproses 1 frame setiap 1 detik
        int currentTime = DateTime.now().millisecondsSinceEpoch;
        if (currentTime - _lastFrameTime < 1000) return;

        _isProcessingFrame = true;
        _lastFrameTime = currentTime;

        final hasil = await _tfliteService.runInferenceFromFrame(image);

        // --- GANTI MENJADI INI ---
        // if (mounted && _isRealTimeMode) {
        //   String labelBaru = hasil['label'];
        //   double skorBaru = hasil['confidence'];

        //   // Hanya percaya jika skor di atas 75%
        //   if (skorBaru > 75.0) {
        //     if (labelBaru == _kandidatPrediksi) {
        //       _konsistensiPrediksi++;
        //     } else {
        //       _kandidatPrediksi = labelBaru;
        //       _konsistensiPrediksi = 1;
        //     }

        //     // Update UI hanya jika arca yang sama terdeteksi 2 detik berturut-turut
        //     if (_konsistensiPrediksi >= 2) {
        //       setState(() {
        //         _hasilPrediksi = labelBaru;
        //         _nilaiKepercayaan = skorBaru;
        //       });
        //     }
        //   } else {
        //     // Reset jika probabilitas turun (misal: blur atau kamera bergerak cepat)
        //     _konsistensiPrediksi = 0; 
        //   }
        // }
        if (mounted && _isRealTimeMode) {
          setState(() {
            _hasilPrediksi = hasil['label'];
            _nilaiKepercayaan = hasil['confidence'];
          });
        }
        _isProcessingFrame = false;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _hasilPrediksi = '';
        _sedangMemproses = true;
      });
      
      final hasil = await _tfliteService.runInference(_image!);
      
      setState(() {
        _hasilPrediksi = hasil['label'];
        _nilaiKepercayaan = hasil['confidence'];
        _sedangMemproses = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Klasifikasi Arca',
          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF3E2723), fontSize: 20),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
        children: [
              // Toggle Mode Modern Minimalis
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFEFEBE9),
                  borderRadius: BorderRadius.circular(25),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildModeButton('Mode Foto', Icons.photo_camera_outlined, !_isRealTimeMode, () => _toggleMode(false)),
                    _buildModeButton('Pemindai Langsung', Icons.videocam_outlined, _isRealTimeMode, () => _toggleMode(true)),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Kotak Visual (Gambar atau Stream Kamera)
              Container(
                height: 320,
                width: 320,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFEBE9),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                  border: Border.all(color: const Color(0xFFD7CCC8), width: 1.5),
                ),
child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _isRealTimeMode
                            ? (_cameraController != null && _cameraController!.value.isInitialized
                                ? CameraPreview(_cameraController!)
                                : const Center(child: CircularProgressIndicator(color: Color(0xFF5D4037))))
                            : (_image != null
                                ? Image.file(_image!, fit: BoxFit.cover)
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_photo_alternate_outlined, size: 64, color: Color(0xFFA1887F)),
                                      SizedBox(height: 12),
                                      Text('Belum ada gambar terpilih', style: TextStyle(color: Color(0xFF8D6E63))),
                                    ],
                                  )),
                      ),
                      if (_isRealTimeMode)
                        Positioned(
                          top: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(radius: 4, backgroundColor: Colors.red),
                                SizedBox(width: 6),
                                Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              
              // Tombol Galeri/Kamera (Hanya muncul jika mode Statis)
// Kartu Hasil Prediksi & Tombol Sejarah
              if (_sedangMemproses)
                const CircularProgressIndicator(color: Color(0xFF5D4037))
              else if (_hasilPrediksi.isNotEmpty)
                Container(
                  width: 320,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE0D7CE)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5D4037).withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Arca $_hasilPrediksi',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF3E2723)),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5EFE6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Akurasi: ${_nilaiKepercayaan.toStringAsFixed(1)}%',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF6D4C41)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5D4037),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        onPressed: _tampilkanInfoArca,
                        icon: const Icon(Icons.auto_stories, size: 18),
                        label: const Text('Fun Fact', style: TextStyle(fontWeight: FontWeight.w600)),
                      )
                    ],
                  ),
                )
              else
                Text(
                  _isRealTimeMode ? 'Arahkan kamera ke objek arca...' : 'Pilih atau ambil foto arca untuk mendeteksi.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF8D6E63)),
                ),

              const SizedBox(height: 28),

              // Tombol Kamera & Galeri (Menggunakan _buildActionButton)
              if (!_isRealTimeMode)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildActionButton('Kamera', Icons.camera_alt_outlined, () => _pickImage(ImageSource.camera)),
                    const SizedBox(width: 16),
                    _buildActionButton('Galeri', Icons.photo_library_outlined, () => _pickImage(ImageSource.gallery)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildModeButton(String label, IconData icon, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF5D4037) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isSelected ? Colors.white : const Color(0xFF795548)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF795548),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper Widget untuk Tombol Kamera & Galeri
  Widget _buildActionButton(String label, IconData icon, VoidCallback onPressed) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: const Color(0xFF5D4037)),
      label: Text(label, style: const TextStyle(color: Color(0xFF5D4037), fontWeight: FontWeight.w600)),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color(0xFFBCAAA4)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: Colors.white,
      ),
    );
  }
}