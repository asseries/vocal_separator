import 'dart:convert';

/// Tonallik ladi (major/minor).
enum KeyMode { major, minor }

extension KeyModeInfo on KeyMode {
  String get label => this == KeyMode.major ? 'major' : 'minor';
  String get labelUz => this == KeyMode.major ? 'major' : 'minor';
}

/// Qo'shiqning sof-DSP tahlili (model talab qilmaydi, har platformada bir xil).
///
/// Bu faqat audio signaldan o'lchanadigan obyektiv xususiyatlar: tempo,
/// tonallik, balandlik, yorqinlik, energiya. Janr/kayfiyatning chuqur (ML)
/// teglashi keyingi fazada qo'shiladi.
class SongAnalysis {
  /// Zarba/daqiqa (tempo).
  final double bpm;

  /// Tonallik tonikasi: 0=C, 1=C#, ... 11=B.
  final int keyRoot;

  /// Lad (major/minor).
  final KeyMode keyMode;

  /// Tonallik aniqligi (0..1) — Krumhansl korrelyatsiyasi.
  final double keyConfidence;

  /// Integral balandlik (RMS), dBFS. 0 = maksimum, manfiy = jimroq.
  final double loudnessDbfs;

  /// Cho'qqi (peak) balandlik, dBFS.
  final double peakDbfs;

  /// Dinamik diapazon (crest factor) = peak − RMS, dB.
  final double dynamicRangeDb;

  /// Spektral markaz (brightness), Hz — tovush yorqinligi.
  final double brightnessHz;

  /// Umumlashtirilgan energiya (0..1).
  final double energy;

  /// Qo'shiq davomiyligi (sekund).
  final double durationSec;

  final DateTime analyzedAt;

  SongAnalysis({
    required this.bpm,
    required this.keyRoot,
    required this.keyMode,
    required this.keyConfidence,
    required this.loudnessDbfs,
    required this.peakDbfs,
    required this.dynamicRangeDb,
    required this.brightnessHz,
    required this.energy,
    required this.durationSec,
    DateTime? analyzedAt,
  }) : analyzedAt = analyzedAt ?? DateTime.now();

  static const List<String> _noteNames = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B',
  ];

  /// Tonallik nomi, masalan "A minor".
  String get keyName => '${_noteNames[keyRoot % 12]} ${keyMode.label}';

  Map<String, dynamic> toJson() => {
        'bpm': bpm,
        'keyRoot': keyRoot,
        'keyMode': keyMode.name,
        'keyConfidence': keyConfidence,
        'loudnessDbfs': loudnessDbfs,
        'peakDbfs': peakDbfs,
        'dynamicRangeDb': dynamicRangeDb,
        'brightnessHz': brightnessHz,
        'energy': energy,
        'durationSec': durationSec,
        'analyzedAt': analyzedAt.toIso8601String(),
      };

  factory SongAnalysis.fromJson(Map<String, dynamic> j) => SongAnalysis(
        bpm: (j['bpm'] as num).toDouble(),
        keyRoot: (j['keyRoot'] as num).toInt(),
        keyMode: KeyMode.values.firstWhere(
          (m) => m.name == j['keyMode'],
          orElse: () => KeyMode.major,
        ),
        keyConfidence: (j['keyConfidence'] as num?)?.toDouble() ?? 0,
        loudnessDbfs: (j['loudnessDbfs'] as num).toDouble(),
        peakDbfs: (j['peakDbfs'] as num?)?.toDouble() ?? 0,
        dynamicRangeDb: (j['dynamicRangeDb'] as num?)?.toDouble() ?? 0,
        brightnessHz: (j['brightnessHz'] as num).toDouble(),
        energy: (j['energy'] as num).toDouble(),
        durationSec: (j['durationSec'] as num?)?.toDouble() ?? 0,
        analyzedAt: DateTime.tryParse(j['analyzedAt'] as String? ?? ''),
      );

  String encode() => jsonEncode(toJson());
  factory SongAnalysis.decode(String s) =>
      SongAnalysis.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
