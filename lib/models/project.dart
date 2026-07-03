import 'dart:convert';

import 'lyrics.dart';
import 'separation_engine.dart';
import 'song_analysis.dart';
import 'stem_kind.dart';

/// Bir loyiha = import qilingan va stemlarga ajratilgan qo'shiq.
enum ProjectStatus { importing, queued, separating, ready, error }

/// Ajratilgan stem fayli (qurilmada saqlangan).
class StemRef {
  final StemKind kind;
  final String path;
  StemRef(this.kind, this.path);

  Map<String, dynamic> toJson() => {'kind': kind.name, 'path': path};
  factory StemRef.fromJson(Map<String, dynamic> j) =>
      StemRef(StemKindInfo.fromName(j['kind'] as String?), j['path'] as String);
}

class Project {
  final String id;
  String name;

  /// Asl fayl (import qilingan).
  final String originalPath;

  /// Ajratilgan stemlar (tayyor bo'lganda to'ldiriladi).
  List<StemRef> stems;

  /// Sekundlarda davomiylik (qo'shiq uzunligi).
  double durationSec;

  /// Ajratish (render) qancha vaqt oldi — sekundlarda.
  double? renderSeconds;

  /// Ajratish boshlangan vaqt (jonli hisoblagich uchun; saqlanmaydi).
  DateTime? startedAt;

  ProjectStatus status;

  /// Qaysi engine (model) bilan ajratilgan.
  SeparationEngine engine;

  /// 0.0 .. 1.0 — ajratish jarayoni.
  double progress;

  /// Xatolik xabari (status == error bo'lganda).
  String? errorMessage;

  /// Sof-DSP tahlil (BPM, tonallik, style prompt). Talab bo'yicha hisoblanadi.
  SongAnalysis? analysis;

  /// Tahlil davom etmoqda (vaqtinchalik; saqlanmaydi).
  bool analyzing = false;

  /// Tahlil jarayoni 0..1 (vaqtinchalik; saqlanmaydi).
  double analysisProgress = 0;

  /// Qo'shiq matni (yuklangan subtitr — LRC/SRT). Karaoke uchun.
  Lyrics? lyrics;

  final DateTime createdAt;

  Project({
    required this.id,
    required this.name,
    required this.originalPath,
    List<StemRef>? stems,
    this.durationSec = 0,
    this.renderSeconds,
    this.status = ProjectStatus.importing,
    this.engine = SeparationEngine.dsp,
    this.progress = 0,
    this.errorMessage,
    this.analysis,
    this.lyrics,
    DateTime? createdAt,
  })  : stems = stems ?? [],
        createdAt = createdAt ?? DateTime.now();

  bool get isReady => status == ProjectStatus.ready && stems.isNotEmpty;

  String? pathOf(StemKind k) {
    for (final s in stems) {
      if (s.kind == k) return s.path;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'originalPath': originalPath,
        'stems': stems.map((s) => s.toJson()).toList(),
        'durationSec': durationSec,
        'renderSeconds': renderSeconds,
        'status': status.name,
        'engine': engine.name,
        'progress': progress,
        'errorMessage': errorMessage,
        'analysis': analysis?.toJson(),
        'lyrics': lyrics?.toJson(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'] as String,
        name: j['name'] as String,
        originalPath: j['originalPath'] as String,
        stems: (j['stems'] as List?)
            ?.map((e) => StemRef.fromJson(e as Map<String, dynamic>))
            .toList(),
        durationSec: (j['durationSec'] as num?)?.toDouble() ?? 0,
        renderSeconds: (j['renderSeconds'] as num?)?.toDouble(),
        status: ProjectStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => ProjectStatus.error,
        ),
        engine: SeparationEngineInfo.fromName(j['engine'] as String?),
        progress: (j['progress'] as num?)?.toDouble() ?? 0,
        errorMessage: j['errorMessage'] as String?,
        analysis: j['analysis'] != null
            ? SongAnalysis.fromJson(j['analysis'] as Map<String, dynamic>)
            : null,
        lyrics: j['lyrics'] != null
            ? Lyrics.fromJson(j['lyrics'] as Map<String, dynamic>)
            : null,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
      );

  String encode() => jsonEncode(toJson());
  factory Project.decode(String s) =>
      Project.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
