import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/lyrics.dart';
import '../models/project.dart';
import '../models/separation_engine.dart';
import '../models/stem_kind.dart';
import 'analysis_service.dart';
import 'audio_io.dart';
import 'separation_service.dart';
import 'storage_service.dart';
import 'subtitle_parser.dart';
import 'wav_io.dart';

/// Ilovaning markaziy holati: loyihalar ro'yxati va ajratish jarayoni.
class AppController extends ChangeNotifier {
  final StorageService _storage = StorageService.instance;
  final SeparationService _sep = SeparationService();
  final AnalysisService _analysis = AnalysisService();

  final List<Project> projects = [];
  bool _loaded = false;
  bool get isLoaded => _loaded;

  /// Yangi loyihalar uchun tanlangan engine (model).
  SeparationEngine selectedEngine = SeparationEngine.mdx;

  void setEngine(SeparationEngine e) {
    if (selectedEngine == e) return;
    selectedEngine = e;
    notifyListeners();
  }

  Future<void> loadProjects() async {
    final list = await _storage.loadProjects();
    projects
      ..clear()
      ..addAll(list);
    _loaded = true;
    notifyListeners();
  }

  /// Tanlangan faylni import qilib, fonda ajratishni boshlaydi.
  /// Yangi (yoki yangilangan) loyihani qaytaradi.
  Future<Project> importAndSeparate(String sourcePath) async {
    final ext = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'audio';
    final baseName = sourcePath.split(Platform.pathSeparator).last;
    final songName = StorageService.safeName(baseName.split('.').first);

    // Papka nomi qo'shiq nomidan; oxiriga takrorlanmaslik uchun qisqa unikal qism.
    final id = '${songName}_${_storage.newId()}';
    final dir = await _storage.projectDir(id);

    final originalDest = '${dir.path}/original.$ext';
    await File(sourcePath).copy(originalDest);

    final project = Project(
      id: id,
      name: songName,
      originalPath: originalDest,
      status: ProjectStatus.queued,
      engine: selectedEngine,
    );
    projects.insert(0, project);
    notifyListeners();
    await _storage.saveProject(project);

    // Navbatga qo'yamiz — ajratishlar ketma-ket bajariladi (parallel emas).
    _enqueue(project);
    return project;
  }

  /// Ajratish navbati: bir vaqtda faqat bitta ajratish ishlaydi.
  /// (Bir nechta ONNX Run'ni bitta sessiyada parallel chaqirish crash beradi.)
  Future<void> _sepQueue = Future.value();

  /// Ajratish davomida jonli vaqt hisoblagichi (har soniyada UI yangilanadi).
  Timer? _ticker;

  void _enqueue(Project project) {
    _sepQueue = _sepQueue.then((_) => _runSeparation(project));
  }

  Future<void> _runSeparation(Project project) async {
    project
      ..status = ProjectStatus.separating
      ..progress = 0
      ..startedAt = DateTime.now()
      ..errorMessage = null;
    notifyListeners();
    _ticker?.cancel();
    _ticker = Timer.periodic(
        const Duration(seconds: 1), (_) => notifyListeners());
    try {
      final mix = await AudioIo.decode(project.originalPath);
      project.durationSec = mix.durationSec;
      notifyListeners();

      final sw = Stopwatch()..start();
      final result = await _sep.separate(
        mix,
        engine: project.engine,
        onProgress: (p) {
          project.progress = p;
          notifyListeners();
        },
      );
      sw.stop();

      final dir = await _storage.projectDir(project.id);
      final stems = <StemRef>[];
      for (final s in result.stems) {
        final path = '${dir.path}/${s.kind.fileName}';
        await WavIo.write(path, s.buffer);
        stems.add(StemRef(s.kind, path));
      }

      project
        ..stems = stems
        ..renderSeconds = sw.elapsedMilliseconds / 1000.0
        ..status = ProjectStatus.ready
        ..progress = 1.0;
      await _storage.saveProject(project);
      notifyListeners();
    } catch (e) {
      project
        ..status = ProjectStatus.error
        ..errorMessage = e.toString();
      await _storage.saveProject(project);
      notifyListeners();
    } finally {
      _ticker?.cancel();
      _ticker = null;
      project.startedAt = null;
      notifyListeners();
    }
  }

  /// Qo'shiqni tahlil qilish (BPM, tonallik, style prompt). Talab bo'yicha.
  ///
  /// Asl miksdan o'qiydi (vokal/instrumental emas — to'liq tovush kerak).
  /// Natija loyihaga saqlanadi. Sof DSP — har platformada bir xil ishlaydi.
  Future<void> analyzeProject(Project p) async {
    if (p.analyzing) return;
    p
      ..analyzing = true
      ..analysisProgress = 0;
    notifyListeners();
    try {
      final mix = await AudioIo.decode(p.originalPath);
      final result = await _analysis.analyze(
        mix,
        onProgress: (prog) {
          p.analysisProgress = prog;
          notifyListeners();
        },
      );
      p.analysis = result;
      await _storage.saveProject(p);
    } catch (e) {
      // Tahlil ixtiyoriy — xato bo'lsa ajratishga ta'sir qilmaydi.
      p.errorMessage = 'Tahlil xatosi: $e';
    } finally {
      p
        ..analyzing = false
        ..analysisProgress = 0;
      notifyListeners();
    }
  }

  /// Subtitr faylini (LRC/SRT) yuklab, qo'shiq matni sifatida saqlaydi.
  ///
  /// Vaqt belgilari pleyer ekranida karaoke sinxronizatsiyasi uchun ishlatiladi.
  Future<void> importSubtitle(Project p, String filePath) async {
    final content = await File(filePath).readAsString();
    final name = filePath.split(Platform.pathSeparator).last;
    final lyrics = SubtitleParser.parse(content, sourceName: name);
    if (lyrics.lines.isEmpty) {
      throw Exception('Subtitr o\'qilmadi (LRC/SRT formati kutilgan).');
    }
    p.lyrics = lyrics;
    await _storage.saveProject(p);
    notifyListeners();
  }

  /// Qo'shiq matnini o'chirish.
  Future<void> clearLyrics(Project p) async {
    p.lyrics = null;
    await _storage.saveProject(p);
    notifyListeners();
  }

  /// Xato bergan loyihada ajratishni qayta boshlash.
  Future<void> retrySeparation(Project p) async {
    p
      ..status = ProjectStatus.queued
      ..progress = 0
      ..errorMessage = null;
    notifyListeners();
    await _storage.saveProject(p);
    _enqueue(p);
  }

  Future<void> deleteProject(Project p) async {
    await _storage.deleteProject(p);
    projects.remove(p);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sep.dispose();
    super.dispose();
  }
}
