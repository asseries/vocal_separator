import 'dart:io';

import 'package:flutter/foundation.dart';

/// Faylni/papkani OS fayl menejerida ochish (desktop).
class Reveal {
  /// Desktop platformada qo'llab-quvvatlanadimi?
  static bool get supported =>
      !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  /// Papkani fayl menejerida ochadi.
  static Future<void> openDir(String dirPath) async {
    if (Platform.isMacOS) {
      await Process.run('open', [dirPath]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', [dirPath]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [dirPath]);
    }
  }

  /// Faylni o'z papkasida belgilab ochadi (macOS/Windows), aks holda papkani.
  static Future<void> revealFile(String filePath) async {
    final dir = File(filePath).parent.path;
    if (Platform.isMacOS) {
      await Process.run('open', ['-R', filePath]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', ['/select,', filePath]);
    } else {
      await openDir(dir);
    }
  }
}
