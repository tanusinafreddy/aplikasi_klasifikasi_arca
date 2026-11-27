import 'package:camera/camera.dart';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class TFLiteService {
  Interpreter? _interpreter;
  List<String>? _labels;

  Future<void> loadModelAndLabels() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/best.tflite');
      final labelData = await rootBundle.loadString('assets/labels.txt');
      _labels = labelData.split('\n').where((s) => s.trim().isNotEmpty).toList();
      debugPrint('Model dan Label berhasil dimuat!');
    } catch (e) {
      debugPrint('Gagal memuat model: $e');
    }
  }

  Future<Map<String, dynamic>> runInference(File image) async {
    if (_interpreter == null || _labels == null) {
      return {'label': 'Model belum siap', 'confidence': 0.0};
    }

    try {
      final imageBytes = await image.readAsBytes();
      final decodedImage = img.decodeImage(imageBytes)!;
      final resizedImage = img.copyResize(decodedImage, width: 224, height: 224);
      
      var input = List.generate(
        1, (i) => List.generate(
          3, (c) => List.generate(
            224, (y) => List.generate(
              224, (x) {
                final pixel = resizedImage.getPixel(x, y);
                if (c == 0) return pixel.r / 255.0; // Red
                if (c == 1) return pixel.g / 255.0; // Green
                return pixel.b / 255.0;             // Blue
              },
            ),
          ),
        ),
      );

      var output = List.generate(1, (i) => List.filled(3, 0.0));
      _interpreter!.run(input, output);

      final probabilitas = output[0];
      double sumExp = 0.0;
      List<double> softmax = [];

      for (var p in probabilitas) {
        double expVal = p;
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

      return {
        'label': _labels![maxIndex],
        'confidence': maxProb * 100
      };

    } catch (e) {
      debugPrint("Error saat inferensi: $e");
      return {'label': 'Gagal mendeteksi', 'confidence': 0.0};
    }
  }

  // Fungsi baru untuk memproses frame dari kamera langsung
  Future<Map<String, dynamic>> runInferenceFromFrame(CameraImage cameraImage) async {
    if (_interpreter == null || _labels == null) {
      return {'label': 'Model belum siap', 'confidence': 0.0};
    }

    try {
      // 1. Konversi piksel dari format sensor kamera (YUV420) ke format RGB standar
      final int width = cameraImage.width;
      final int height = cameraImage.height;
      final int uvRowStride = cameraImage.planes[1].bytesPerRow;
      final int uvPixelStride = cameraImage.planes[1].bytesPerPixel ?? 1;

      var image = img.Image(width: width, height: height);

      for (int y = 0; y < height; y++) {
        int pY = y * cameraImage.planes[0].bytesPerRow;
        int pUV = (y >> 1) * uvRowStride;

        for (int x = 0; x < width; x++) {
          final uvOffset = pUV + ((x >> 1) * uvPixelStride);
          final yp = cameraImage.planes[0].bytes[pY];
          final up = cameraImage.planes[1].bytes[uvOffset];
          final vp = cameraImage.planes[2].bytes[uvOffset];

          int r = (yp + vp * 1436 / 1024 - 179).round().clamp(0, 255);
          int g = (yp - up * 46549 / 131072 + 44 - vp * 93604 / 131072 + 91).round().clamp(0, 255);
          int b = (yp + up * 1814 / 1024 - 227).round().clamp(0, 255);

          image.setPixelRgb(x, y, r, g, b);
          pY++;
        }
      }

      // 2. Resize ke ukuran input model (224x224)
      final resizedImage = img.copyResize(image, width: 224, height: 224);
      
      // 3. Matriks ekstraksi nilai RGB yang dibagi 255.0 (Sudah disesuaikan kembali)
      var input = List.generate(
        1, (i) => List.generate(
          3, (c) => List.generate(
            224, (y) => List.generate(
              224, (x) {
                final pixel = resizedImage.getPixel(x, y);
                if (c == 0) return pixel.r / 255.0; 
                if (c == 1) return pixel.g / 255.0; 
                return pixel.b / 255.0;             
              },
            ),
          ),
        ),
      );

      var output = List.generate(1, (i) => List.filled(3, 0.0));
      _interpreter!.run(input, output);

      final probabilitas = output[0];
      double sumExp = 0.0;
      List<double> softmax = [];

      for (var p in probabilitas) {
        double expVal = p;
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

      return {
        'label': _labels![maxIndex],
        'confidence': maxProb * 100
      };
    } catch (e) {
      debugPrint("Error frame: $e");
      return {'label': 'Gagal memproses frame', 'confidence': 0.0};
    }
  }
}