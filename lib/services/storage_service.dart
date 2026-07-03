import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/project.dart';

/// Loyihalarni qurilma xotirasida saqlash/yuklash.
///
/// Tuzilma:
/// - `documents/projects/{id}/meta.json`
/// - `documents/projects/{id}/original.{ext}`
/// - `documents/projects/{id}/vocal.wav`
/// - `documents/projects/{id}/instrumental.wav`
/// - `documents/exports/{file}.(wav|mp3)` — saqlangan mikslar
class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  Directory? _root;

  Future<Directory> get _docs async =>
      _root ??= await getApplicationDocumentsDirectory();

  Future<Directory> projectsDir() async {
    final d = Directory('${(await _docs).path}/projects');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<Directory> projectDir(String id) async {
    final d = Directory('${(await projectsDir()).path}/$id');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<Directory> exportsDir() async {
    final d = Directory('${(await _docs).path}/exports');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  Future<void> saveProject(Project p) async {
    final dir = await projectDir(p.id);
    final f = File('${dir.path}/meta.json');
    await f.writeAsString(p.encode());
  }

  Future<List<Project>> loadProjects() async {
    final dir = await projectsDir();
    final out = <Project>[];
    await for (final e in dir.list()) {
      if (e is Directory) {
        final meta = File('${e.path}/meta.json');
        if (await meta.exists()) {
          try {
            out.add(Project.decode(await meta.readAsString()));
          } catch (_) {/* buzilgan meta — o'tkazib yuboramiz */}
        }
      }
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  Future<void> deleteProject(Project p) async {
    final dir = await projectDir(p.id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Eksport fayllari ro'yxati (saqlangan mikslar).
  Future<List<File>> listExports() async {
    final dir = await exportsDir();
    final files = <File>[];
    await for (final e in dir.list()) {
      if (e is File) files.add(e);
    }
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Xavfsiz fayl nomi yaratish.
  static String safeName(String raw) {
    // Faqat fayl tizimi uchun xavfli belgilarni almashtiramiz. Kirill, o'zbek
    // va boshqa Unicode harflar saqlanadi (ilgari [^\w] hammasini o'chirardi).
    var base = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
        .trim()
        // Oxiridagi nuqta/bo'shliqlar (ba'zi FS'da muammo) — olib tashlaymiz.
        .replaceAll(RegExp(r'[. ]+$'), '');
    return base.isEmpty ? 'audio' : base;
  }

  /// JSON helper (kelajakda kerak bo'lsa).
  static String pretty(Object o) =>
      const JsonEncoder.withIndent('  ').convert(o);
}
