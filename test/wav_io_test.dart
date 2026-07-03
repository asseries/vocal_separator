import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_separator/services/audio_buffer.dart';
import 'package:vocal_separator/services/wav_io.dart';

void main() {
  test('WAV 16-bit yozish/oqish round-trip', () {
    const sr = 44100;
    const frames = 1000;
    final left = Float32List(frames);
    final right = Float32List(frames);
    for (var i = 0; i < frames; i++) {
      left[i] = (i % 2 == 0) ? 0.5 : -0.5;
      right[i] = (i % 4 == 0) ? 0.25 : -0.25;
    }
    final buf = AudioBuffer(sampleRate: sr, samples: [left, right]);

    final bytes = WavIo.encode16(buf);
    final decoded = WavIo.decode(bytes);

    expect(decoded.sampleRate, sr);
    expect(decoded.channels, 2);
    expect(decoded.frames, frames);
    // 16-bit kvantlash xatosi kichik bo'lishi kerak.
    expect((decoded.samples[0][0] - 0.5).abs(), lessThan(0.001));
    expect((decoded.samples[1][0] - 0.25).abs(), lessThan(0.001));
  });
}
