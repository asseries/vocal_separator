import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

/// Asset modelni Application Support'ga ko'chiradi (onnxruntime `fromFile`
/// mmap qila olishi uchun haqiqiy fayl kerak).
///
/// Mavjud nusxa eskirgan bo'lsa qayta yozadi — **hajm bir xil bo'lsa ham**
/// header (masalan ir_version) farq qilsa qayta ko'chiradi.
Future<File> materializeModel(
  String assetPath,
  String fileName, {
  String? notFoundMessage,
}) async {
  final dir = await getApplicationSupportDirectory();
  final f = File('${dir.path}/$fileName');

  final ByteData data;
  try {
    data = await rootBundle.load(assetPath);
  } catch (_) {
    throw Exception(notFoundMessage ?? 'Model topilmadi: $assetPath');
  }
  final bytes = data.buffer.asUint8List();

  if (await _isStale(f, bytes)) {
    await f.writeAsBytes(bytes, flush: true);
  }
  return f;
}

Future<bool> _isStale(File f, Uint8List bytes) async {
  if (!await f.exists()) return true;
  if (await f.length() != bytes.length) return true;
  // Header'ni solishtiramiz (ONNX ir_version/opset shu yerda joylashadi).
  final n = bytes.length < 65536 ? bytes.length : 65536;
  final raf = await f.open();
  try {
    final head = await raf.read(n);
    for (var i = 0; i < n; i++) {
      if (head[i] != bytes[i]) return true;
    }
  } finally {
    await raf.close();
  }
  return false;
}
