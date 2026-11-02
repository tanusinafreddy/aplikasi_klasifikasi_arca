import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'dart:math';

void main() {
  runApp(const KlasifikasiArcaApp());
}

class KlasifikasiArcaApp extends StatelessWidget {
  const KlasifikasiArcaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Klasifikasi Arca',
      theme: ThemeData(
        primarySwatch: Colors.brown,
        useMaterial3: true,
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

  Interpreter? _interpreter;
  List<String>? _labels;

  String _hasilPrediksi = '';
  double _nilaiKepercayaan = 0.0;
  bool _sedangMemproses = false;

  @override
  void initState() {
    super.initState();
    _loadModelAndLabels();
  }

  // load model
  Future<void> _loadModelAndLabels() async {
    try {
      // load tflite
      _interpreter = await Interpreter.fromAsset('assets/best.tflite');
      
      // label
      final labelData = await rootBundle.loadString('assets/labels.txt');
      _labels = labelData.split('\n').where((s) => s.trim().isNotEmpty).toList();
      
      debugPrint('Model dan Label berhasil dimuat!');
    } catch (e) {
      debugPrint('Gagal memuat model: $e');
    }
  }

  // parsing image
  Future<void> _pickImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
        _hasilPrediksi = '';
        _sedangMemproses = true;
      });
      
      // classification
      await _runInference();
    }
  }

  // preprocessing + inference
  Future<void> _runInference() async {
    if (_image == null || _interpreter == null || _labels == null) return;

    try {
      // resizing
      final imageBytes = await _image!.readAsBytes();
      final decodedImage = img.decodeImage(imageBytes)!;
      final resizedImage = img.copyResize(decodedImage, width: 224, height: 224);
      
      
      var input = List.generate(
        1, // Batch size
        (i) => List.generate(
          3, // Channels (R, G, B)
          (c) => List.generate(
            224, // Height
            (y) => List.generate(
              224, // Width
              (x) {
                final pixel = resizedImage.getPixel(x, y);
                // Kembalikan nilai piksel sesuai channel warna (0=R, 1=G, 2=B)
                if (c == 0) return pixel.r / 255.0; // Red
                if (c == 1) return pixel.g / 255.0; // Green
                return pixel.b / 255.0;             // Blue
              },
            ),
          ),
        ),
      );

      // outputresult
      var output = List.generate(1, (i) => List.filled(3, 0.0));

      // execute model
      _interpreter!.run(input, output);

      // highest probability
      final probabilitas = output[0];
      double sumExp = 0.0;
      List<double> softmax = [];

      for (var p in probabilitas) {
        double expVal = exp(p);
        softmax.add(expVal);
        sumExp += expVal;
      }

      double maxProb = 0.0;
      int maxIndex = 0;
      for (int i = 0; i < softmax.length; i++) {
        double finalProb = softmax[i] / sumExp;
        if (finalProb > maxProb) {
          maxProb = finalProb;
          maxIndex = i;
        }
      }

      // interface
      setState(() {
        _hasilPrediksi = _labels![maxIndex];
        _nilaiKepercayaan = maxProb * 100; // Jadikan persen
        _sedangMemproses = false;
      });

    } catch (e) {
      debugPrint("Error saat inferensi: $e");
      setState(() {
        _hasilPrediksi = "Gagal mendeteksi";
        _sedangMemproses = false;
      });
    }
  }

  // interface
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deteksi Arca AI', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.brown[700],
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // image box
              Container(
                height: 300,
                width: 300,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.brown, width: 2),
                ),
                child: _image != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.file(_image!, fit: BoxFit.cover),
                      )
                    : const Icon(Icons.image, size: 100, color: Colors.grey),
              ),
              const SizedBox(height: 30),

              // result
              if (_sedangMemproses)
                const CircularProgressIndicator()
              else if (_hasilPrediksi.isNotEmpty)
                Column(
                  children: [
                    Text(
                      'Arca $_hasilPrediksi',
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.brown),
                    ),
                    Text(
                      'Tingkat Akurasi: ${_nilaiKepercayaan.toStringAsFixed(1)}%',
                      style: const TextStyle(fontSize: 18, color: Colors.black54),
                    ),
                  ],
                )
              else
                const Text('Silakan pilih atau ambil foto arca.', style: TextStyle(fontSize: 16)),
              
              const SizedBox(height: 40),
              
              // kamera /  galeri button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Kamera'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeri'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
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