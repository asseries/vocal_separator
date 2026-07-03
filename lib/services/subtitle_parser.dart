import '../models/lyrics.dart';

/// LRC va SRT subtitr fayllarini [Lyrics] ga aylantiradi.
///
/// Format avtomatik aniqlanadi: `-->` bo'lsa SRT, `[mm:ss]` bo'lsa LRC.
class SubtitleParser {
  /// Fayl mazmunidan Lyrics yasaydi. Vaqt belgilari karaoke uchun ishlatiladi.
  static Lyrics parse(String content, {String sourceName = 'subtitle'}) {
    final isSrt = content.contains('-->');
    final lines = isSrt ? _parseSrt(content) : _parseLrc(content);
    return Lyrics(
      language: '',
      lines: lines,
      model: isSrt ? 'srt' : 'lrc',
    );
  }

  // ---- LRC ----
  // [mm:ss.xx] matn   (bir qatorda bir nechta belgi bo'lishi mumkin)
  static final RegExp _lrcTag = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');

  static List<LyricLine> _parseLrc(String content) {
    final timed = <(double, String)>[];
    for (final raw in content.split('\n')) {
      final matches = _lrcTag.allMatches(raw).toList();
      if (matches.isEmpty) continue;
      final text = raw.replaceAll(_lrcTag, '').trim();
      if (text.isEmpty) continue;
      for (final m in matches) {
        final mm = int.parse(m.group(1)!);
        final ss = int.parse(m.group(2)!);
        final frec = m.group(3);
        var frac = 0.0;
        if (frec != null) {
          frac = int.parse(frec) / (frec.length == 2 ? 100 : 1000);
        }
        timed.add((mm * 60 + ss + frac, text));
      }
    }
    timed.sort((a, b) => a.$1.compareTo(b.$1));
    return _toLines(timed);
  }

  // ---- SRT ----
  // 1\n 00:00:12,000 --> 00:00:15,000 \n matn \n\n
  static final RegExp _srtTime = RegExp(
      r'(\d{2}):(\d{2}):(\d{2})[,.](\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2})[,.](\d{3})');

  static List<LyricLine> _parseSrt(String content) {
    final out = <LyricLine>[];
    final blocks = content.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'));
    for (final block in blocks) {
      final m = _srtTime.firstMatch(block);
      if (m == null) continue;
      final start = _hms(m, 1);
      final end = _hms(m, 5);
      // Vaqt qatoridan keyingi matn (bir nechta qator bo'lishi mumkin).
      final lines = block.split('\n');
      final ti = lines.indexWhere((l) => _srtTime.hasMatch(l));
      final text =
          lines.sublist(ti + 1).map((l) => l.trim()).where((l) => l.isNotEmpty).join(' ');
      if (text.isEmpty) continue;
      out.add(LyricLine(start: start, end: end, text: text));
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  static double _hms(RegExpMatch m, int i) =>
      int.parse(m.group(i)!) * 3600 +
      int.parse(m.group(i + 1)!) * 60 +
      int.parse(m.group(i + 2)!) +
      int.parse(m.group(i + 3)!) / 1000;

  /// (vaqt, matn) ro'yxatidan qatorlar — har birining tugashi keyingisining
  /// boshlanishi (oxirgisi +4s).
  static List<LyricLine> _toLines(List<(double, String)> timed) {
    final out = <LyricLine>[];
    for (var i = 0; i < timed.length; i++) {
      final start = timed[i].$1;
      final end = i + 1 < timed.length ? timed[i + 1].$1 : start + 4;
      out.add(LyricLine(start: start, end: end, text: timed[i].$2));
    }
    return out;
  }
}
