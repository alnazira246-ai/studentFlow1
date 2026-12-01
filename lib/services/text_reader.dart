import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads text from a photo on the device (ML Kit, Latin script).
/// Works offline; the image never leaves the phone.
class TextReader {
  Future<String> readImage(String path) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(path),
      );
      return joinOcrRows([
        for (final block in result.blocks)
          for (final line in block.lines)
            OcrLine(
              line.text,
              line.boundingBox.left,
              line.boundingBox.top,
              line.boundingBox.height,
            ),
      ]);
    } finally {
      await recognizer.close();
    }
  }
}

/// A line of text found in a photo with its position.
class OcrLine {
  const OcrLine(this.text, this.left, this.top, this.height);
  final String text;
  final double left;
  final double top;
  final double height;
  double get mid => top + height / 2;
}

/// Text recognition often returns a table's columns separately (codes in
/// one block, names in another). This puts pieces that sit side by side
/// back on one line, ordered left to right.
String joinOcrRows(List<OcrLine> lines) {
  final sorted = [...lines]..sort((a, b) => a.mid.compareTo(b.mid));
  final rows = <List<OcrLine>>[];
  for (final l in sorted) {
    if (rows.isNotEmpty) {
      final row = rows.last;
      final mid = row.map((r) => r.mid).reduce((a, b) => a + b) / row.length;
      final h = row.map((r) => r.height).reduce((a, b) => a + b) / row.length;
      if ((l.mid - mid).abs() < 0.5 * (h < l.height ? h : l.height)) {
        row.add(l);
        continue;
      }
    }
    rows.add([l]);
  }
  return rows
      .map(
        (r) => (r..sort((a, b) => a.left.compareTo(b.left)))
            .map((l) => l.text.trim())
            .join('  '),
      )
      .join('\n');
}
