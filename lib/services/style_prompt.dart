import '../models/song_analysis.dart';

/// [SongAnalysis] dan o'qiladigan "style prompt" matnini yasaydi.
///
/// Ikki ko'rinish:
///   - [describeUz] — o'zbekcha tabiiy tavsif (foydalanuvchi uchun)
///   - [promptTags] — inglizcha qisqa teglar (AI musiqa generatorlari uchun)
///
/// Eslatma: bu obyektiv DSP xususiyatlaridan kelib chiqadi. Aniq janr (pop,
/// rock...) ML model qo'shilganda (keyingi faza) aniqroq bo'ladi.
class StylePrompt {
  /// Tempo toifasi.
  static String _tempoUz(double bpm) {
    if (bpm < 70) return 'sekin (ballada)';
    if (bpm < 100) return "o'rtacha temp";
    if (bpm < 130) return 'jonli';
    return 'tez';
  }

  static String _tempoEn(double bpm) {
    if (bpm < 70) return 'slow, ballad';
    if (bpm < 100) return 'mid-tempo';
    if (bpm < 130) return 'upbeat';
    return 'fast, energetic';
  }

  static String _brightnessUz(double hz) {
    if (hz < 1500) return 'iliq, past tovushli';
    if (hz < 3000) return 'muvozanatli tovushli';
    return 'yorqin, o\'tkir tovushli';
  }

  static String _brightnessEn(double hz) {
    if (hz < 1500) return 'warm, mellow';
    if (hz < 3000) return 'balanced';
    return 'bright, crisp';
  }

  static String _energyUz(double e) {
    if (e < 0.35) return 'past energiya';
    if (e < 0.7) return "o'rtacha energiya";
    return 'baquvvat';
  }

  static String _energyEn(double e) {
    if (e < 0.35) return 'low energy';
    if (e < 0.7) return 'moderate energy';
    return 'high energy';
  }

  static String _dynamicsUz(double dr) =>
      dr < 6 ? 'siqilgan (compressed)' : 'dinamik';

  static String _moodUz(SongAnalysis a) {
    final minor = a.keyMode == KeyMode.minor;
    if (minor && a.energy < 0.5) return 'melanxolik, hissiy';
    if (minor) return 'dramatik, kuchli';
    if (a.energy >= 0.6) return 'quvnoq, ko\'taruvchi';
    return 'yorug\', tinch';
  }

  static String _moodEn(SongAnalysis a) {
    final minor = a.keyMode == KeyMode.minor;
    if (minor && a.energy < 0.5) return 'melancholic, emotional';
    if (minor) return 'dramatic, intense';
    if (a.energy >= 0.6) return 'happy, uplifting';
    return 'bright, calm';
  }

  /// O'zbekcha tabiiy tavsif (bir-ikki jumla).
  static String describeUz(SongAnalysis a) {
    final bpm = a.bpm.round();
    return '${_moodUz(a).replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase())} '
        'kompozitsiya — ${_tempoUz(a.bpm)} ($bpm BPM), ${a.keyName}, '
        '${_brightnessUz(a.brightnessHz)}, ${_energyUz(a.energy)}, '
        '${_dynamicsUz(a.dynamicRangeDb)}.';
  }

  /// AI musiqa generatorlari uchun inglizcha teglar (vergul bilan).
  static String promptTags(SongAnalysis a) {
    final tags = <String>[
      _moodEn(a),
      _tempoEn(a.bpm),
      '${a.bpm.round()} BPM',
      a.keyName,
      _brightnessEn(a.brightnessHz),
      _energyEn(a.energy),
    ];
    return tags.join(', ');
  }
}
