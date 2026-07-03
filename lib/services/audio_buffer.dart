import 'dart:typed_data';

/// Planar (kanal bo'yicha ajratilgan) float audio buffer.
///
/// [samples] uzunligi [channels] ga teng; har biri [frames] ta namuna.
/// Qiymatlar odatda [-1.0, 1.0] oralig'ida.
class AudioBuffer {
  final int sampleRate;
  final List<Float32List> samples; // [channel][frame]

  AudioBuffer({required this.sampleRate, required this.samples});

  int get channels => samples.length;
  int get frames => samples.isEmpty ? 0 : samples.first.length;
  double get durationSec => frames / sampleRate;

  /// Bo'sh (jim) buffer yaratish.
  factory AudioBuffer.silence({
    required int sampleRate,
    required int channels,
    required int frames,
  }) {
    return AudioBuffer(
      sampleRate: sampleRate,
      samples: List.generate(channels, (_) => Float32List(frames)),
    );
  }
}
