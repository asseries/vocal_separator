import 'dart:convert';

/// Bitta matn segmenti (vaqt belgilari bilan — karaoke/LRC uchun).
class LyricLine {
  /// Boshlanish vaqti (sekund).
  final double start;

  /// Tugash vaqti (sekund).
  final double end;

  /// Matn (bir qator).
  final String text;

  LyricLine({required this.start, required this.end, required this.text});

  Map<String, dynamic> toJson() => {'s': start, 'e': end, 't': text};
  factory LyricLine.fromJson(Map<String, dynamic> j) => LyricLine(
        start: (j['s'] as num).toDouble(),
        end: (j['e'] as num).toDouble(),
        text: j['t'] as String,
      );
}

/// Qo'shiq matni — ASR (Whisper) natijasi.
class Lyrics {
  /// Aniqlangan til kodi (masalan "uz", "en", "ru").
  final String language;

  /// Vaqtli qatorlar.
  final List<LyricLine> lines;

  /// Qaysi model bilan yozilgan (masalan "whisper-base", "manual").
  final String model;

  /// Foydalanuvchi tahrirlagan/qo'lda kiritgan matn (mavjud bo'lsa, shu
  /// ko'rsatiladi). ASR qatorlari [lines] da saqlanib qoladi.
  String? editedText;

  final DateTime createdAt;

  Lyrics({
    required this.language,
    required this.lines,
    required this.model,
    this.editedText,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Tahrirlangan matn bormi.
  bool get isEdited => editedText != null && editedText!.trim().isNotEmpty;

  /// ASR qatorlaridan tuzilgan to'liq matn (xom, bir qatordan).
  String get rawText => lines.map((l) => l.text.trim()).join('\n');

  /// Vaqt oralig'iga ko'ra kupletlarga ajratilgan matn (sherdek — bo'sh qator
  /// bilan). 2 sekunddan katta jimlik = yangi kuplet.
  String get formattedText {
    if (lines.isEmpty) return editedText ?? '';
    final sb = StringBuffer();
    for (var i = 0; i < lines.length; i++) {
      if (i > 0 && lines[i].start - lines[i - 1].end > 2.0) sb.writeln();
      sb.writeln(lines[i].text.trim());
    }
    return sb.toString().trimRight();
  }

  /// Ko'rsatiladigan/eksport qilinadigan matn: tahrirlangan bo'lsa o'sha,
  /// aks holda kupletli ASR matni.
  String get displayText => isEdited ? editedText!.trim() : formattedText;

  /// Eski moslik uchun.
  String get fullText => displayText;

  /// LRC (karaoke) formati: `[mm:ss.xx] matn`.
  String toLrc() {
    final sb = StringBuffer();
    for (final l in lines) {
      final m = l.start ~/ 60;
      final s = l.start - m * 60;
      final mm = m.toString().padLeft(2, '0');
      final ss = s.toStringAsFixed(2).padLeft(5, '0');
      sb.writeln('[$mm:$ss] ${l.text.trim()}');
    }
    return sb.toString();
  }

  Map<String, dynamic> toJson() => {
        'language': language,
        'model': model,
        'editedText': editedText,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Lyrics.fromJson(Map<String, dynamic> j) => Lyrics(
        language: j['language'] as String? ?? '',
        model: j['model'] as String? ?? '',
        editedText: j['editedText'] as String?,
        lines: (j['lines'] as List?)
                ?.map((e) => LyricLine.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
      );

  /// Qo'lda kiritilgan matndan Lyrics (ASR qatorlarisiz).
  factory Lyrics.manual(String text, {String language = ''}) =>
      Lyrics(language: language, lines: [], model: 'manual', editedText: text);

  String encode() => jsonEncode(toJson());
  factory Lyrics.decode(String s) =>
      Lyrics.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
