import 'dart:math' as math;
import 'dart:typed_data';

import '../models/separation_engine.dart';
import '../models/stem_kind.dart';
import 'audio_buffer.dart';
import 'demucs_engine.dart';
import 'mdx_engine.dart';
import 'separation_result.dart';

export 'separation_result.dart';

/// Ajratish dispatcher'i: tanlangan engine bo'yicha mos algoritmni chaqiradi.
///
///   - [SeparationEngine.dsp]    → tez DSP (modelsiz, sifat past)
///   - [SeparationEngine.mdx]    → MDX-Net (AI, offline model)
///   - [SeparationEngine.demucs] → Demucs htdemucs (AI, og'ir)
class SeparationService {
  MdxEngine? _mdx;
  DemucsEngine? _demucs;

  Future<SeparationResult> separate(
    AudioBuffer mix, {
    required SeparationEngine engine,
    void Function(double progress)? onProgress,
  }) async {
    switch (engine) {
      case SeparationEngine.dsp:
        return _dspSeparate(mix, onProgress: onProgress);
      case SeparationEngine.mdx:
        _mdx ??= MdxEngine();
        return _mdx!.separate(mix, onProgress: onProgress);
      case SeparationEngine.demucs:
        _demucs ??= DemucsEngine();
        return _demucs!.separate(mix, onProgress: onProgress);
    }
  }

  /// Modelsiz tez ajratish: stereo "center-cancel" (karaoke) usuli.
  ///
  ///   vocal        ≈ markaz (mid)  = (L + R) / 2  — ikkala kanalda
  ///   instrumental ≈ yon (side)   = L − mid, R − mid
  ///
  /// vocal + instrumental = asl signal (faderlar mos ishlaydi).
  Future<SeparationResult> _dspSeparate(
    AudioBuffer mix, {
    void Function(double progress)? onProgress,
  }) async {
    final total = mix.frames;
    final stereo = mix.channels >= 2;
    final left = mix.samples[0];
    final right = stereo ? mix.samples[1] : mix.samples[0];

    final vL = Float32List(total);
    final vR = Float32List(total);
    final iL = Float32List(total);
    final iR = Float32List(total);

    onProgress?.call(0.05);
    const chunk = 200000;
    for (var start = 0; start < total; start += chunk) {
      final end = math.min(start + chunk, total);
      for (var i = start; i < end; i++) {
        final l = left[i];
        final r = right[i];
        final mid = (l + r) * 0.5;
        vL[i] = mid;
        vR[i] = mid;
        iL[i] = l - mid;
        iR[i] = r - mid;
      }
      onProgress?.call((end / total).clamp(0.05, 1.0));
      await Future<void>.delayed(Duration.zero);
    }
    onProgress?.call(1.0);

    return SeparationResult([
      SeparationStem(
          StemKind.vocals, AudioBuffer(sampleRate: mix.sampleRate, samples: [vL, vR])),
      SeparationStem(StemKind.instrumental,
          AudioBuffer(sampleRate: mix.sampleRate, samples: [iL, iR])),
    ]);
  }

  void dispose() {
    _mdx?.dispose();
    _demucs?.dispose();
  }
}
