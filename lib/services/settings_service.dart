import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Ilova sozlamalari (documents/settings.json da saqlanadi).
class SettingsService extends ChangeNotifier {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  /// Mikslarni saqlash uchun standart papka (foydalanuvchi tanlagan yo'l).
  /// null bo'lsa — birinchi saqlashda so'raladi.
  String? defaultExportDir;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<File> get _file async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/settings.json');
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final f = await _file;
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        defaultExportDir = j['defaultExportDir'] as String?;
      }
    } catch (_) {/* buzilgan sozlama — e'tiborsiz */}
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final f = await _file;
    await f.writeAsString(jsonEncode({'defaultExportDir': defaultExportDir}));
  }

  Future<void> setDefaultExportDir(String? path) async {
    defaultExportDir = path;
    notifyListeners();
    await _persist();
  }

  /// Tanlangan papka hozir mavjud va yozish mumkinmi?
  Future<bool> isExportDirUsable() async {
    final d = defaultExportDir;
    if (d == null) return false;
    return Directory(d).exists();
  }
}
