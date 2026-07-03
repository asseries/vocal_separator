import 'package:flutter/material.dart';

/// Ajratish dvigateli (model) turi.
enum SeparationEngine {
  /// Tez DSP (stereo center-cancel). Modelsiz, darhol. Sifat past.
  dsp,

  /// MDX-Net (UVR). Neyron tarmoq, offline model. Yuqori sifat.
  mdx,

  /// Demucs (htdemucs). Eng yuqori sifat, og'ir.
  demucs,
}

extension SeparationEngineInfo on SeparationEngine {
  /// To'liq nom (selektor uchun).
  String get label => switch (this) {
        SeparationEngine.dsp => 'Tez (DSP)',
        SeparationEngine.mdx => 'MDX-Net',
        SeparationEngine.demucs => 'Demucs',
      };

  /// Qisqa belgi (badge uchun).
  String get short => switch (this) {
        SeparationEngine.dsp => 'DSP',
        SeparationEngine.mdx => 'MDX',
        SeparationEngine.demucs => 'Demucs',
      };

  /// Tavsif.
  String get description => switch (this) {
        SeparationEngine.dsp => 'Modelsiz, darhol. Sifat past.',
        SeparationEngine.mdx => 'AI model, offline. Sifat yuqori.',
        SeparationEngine.demucs => 'Eng yuqori sifat. Og\'ir.',
      };

  /// Badge rangi.
  Color get color => switch (this) {
        SeparationEngine.dsp => const Color(0xFF9CA3AF),
        SeparationEngine.mdx => const Color(0xFF22C55E),
        SeparationEngine.demucs => const Color(0xFF7C5CFF),
      };

  static SeparationEngine fromName(String? name) =>
      SeparationEngine.values.firstWhere(
        (e) => e.name == name,
        orElse: () => SeparationEngine.dsp,
      );
}
