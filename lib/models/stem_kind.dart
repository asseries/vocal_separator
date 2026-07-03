import 'package:flutter/material.dart';

/// Ajratilgan audio qism turi.
enum StemKind { vocals, instrumental, drums, bass, other }

extension StemKindInfo on StemKind {
  /// Ko'rsatiladigan nom (o'zbekcha).
  String get label => switch (this) {
        StemKind.vocals => 'Vokal',
        StemKind.instrumental => 'Musiqa',
        StemKind.drums => 'Baraban',
        StemKind.bass => 'Bas',
        StemKind.other => 'Boshqa',
      };

  /// WAV fayl nomi (loyiha papkasida).
  String get fileName => '$name.wav';

  IconData get icon => switch (this) {
        StemKind.vocals => Icons.mic_rounded,
        StemKind.instrumental => Icons.music_note_rounded,
        StemKind.drums => Icons.graphic_eq_rounded,
        StemKind.bass => Icons.speaker_rounded,
        StemKind.other => Icons.piano_rounded,
      };

  Color get color => switch (this) {
        StemKind.vocals => const Color(0xFF7C5CFF),
        StemKind.instrumental => const Color(0xFF22C55E),
        StemKind.drums => const Color(0xFFF59E0B),
        StemKind.bass => const Color(0xFFEF4444),
        StemKind.other => const Color(0xFF06B6D4),
      };

  static StemKind fromName(String? n) => StemKind.values.firstWhere(
        (e) => e.name == n,
        orElse: () => StemKind.other,
      );
}
