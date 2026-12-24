import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../phone/extractor.dart';

/// Reads text from an image, on the phone and without internet.
abstract class ImageReader {
  Future<List<OcrLine>> read(String path);
}

class MlKitReader implements ImageReader {
  @override
  Future<List<OcrLine>> read(String path) async {
    final recognizer = TextRecognizer();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(path),
      );
      return [
        for (final b in result.blocks)
          for (final l in b.lines) OcrLine(l.text, l.boundingBox),
      ];
    } finally {
      await recognizer.close();
    }
  }
}
