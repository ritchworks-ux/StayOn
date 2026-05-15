import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  // Hard ceiling on extracted text to prevent runaway memory use in controllers.
  static const _maxExtractedLength = 4000;

  /// Extracts text from [imagePath] using on-device ML Kit (no network call).
  /// Returns empty string on web, if the file doesn't exist, or on any error.
  static Future<String> extractText(String imagePath) async {
    if (kIsWeb) return '';

    final file = File(imagePath);
    if (!await file.exists()) {
      debugPrint('StayOn: OCR skipped — file not found at $imagePath');
      return '';
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFile(file);
      final result = await recognizer.processImage(inputImage);
      final text = result.text.trim();
      if (text.length > _maxExtractedLength) {
        return text.substring(0, _maxExtractedLength);
      }
      return text;
    } catch (error) {
      debugPrint('StayOn: OCR failed. $error');
      return '';
    } finally {
      await recognizer.close();
    }
  }

  static bool isImagePath(String path) {
    final lower = path.trim().toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif');
  }
}
