import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_separator/models/song_analysis.dart';
import 'package:vocal_separator/services/analysis_service.dart';
import 'package:vocal_separator/services/audio_buffer.dart';

/// `freqs` chastotalaridagi sinuslar yig'indisidan stereo buffer yasaydi.
AudioBuffer _tone(List<double> freqs, double seconds, int sr) {
  final n = (seconds * sr).round();
  final ch = Float32List(n);
  for (var i = 0; i < n; i++) {
    double s = 0;
    for (final f in freqs) {
      s += math.sin(2 * math.pi * f * i / sr);
    }
    ch[i] = (s / freqs.length) * 0.7;
  }
  return AudioBuffer(sampleRate: sr, samples: [ch, Float32List.fromList(ch)]);
}

void main() {
  const sr = 44100;

  test('Tonallik: A-minor akkordi A minor sifatida aniqlanadi', () async {
    // A minor triad: A4(440), C5(523.25), E5(659.25).
    final buf = _tone([440.0, 523.25, 659.25], 4, sr);
    final a = await AnalysisService().analyze(buf);
    expect(a.keyMode, KeyMode.minor);
    // Tonika A (root 9) bo'lishi kutiladi.
    expect(a.keyRoot, 9, reason: 'A = pitch class 9');
  });

  test('Tempo: 120 BPM impulslar ~120 BPM beradi', () async {
    // Har 0.5 s da (= 120 BPM) qisqa "klik".
    const seconds = 8;
    final n = seconds * sr;
    final ch = Float32List(n);
    final period = (sr * 0.5).round(); // 120 BPM
    for (var t = 0; t < n; t += period) {
      for (var i = 0; i < 800 && t + i < n; i++) {
        // Qisqa so'nuvchi shovqin paketi (keng spektrli onset).
        final env = math.exp(-i / 120.0);
        ch[t + i] = env * (math.Random(t + i).nextDouble() * 2 - 1);
      }
    }
    final buf =
        AudioBuffer(sampleRate: sr, samples: [ch, Float32List.fromList(ch)]);
    final a = await AnalysisService().analyze(buf);
    // 120 BPM yoki oktava xatosi (60/240) yaqinida bo'lishi mumkin.
    final candidates = [120.0, 60.0, 240.0];
    final closest = candidates
        .map((c) => (a.bpm - c).abs())
        .reduce((x, y) => x < y ? x : y);
    expect(closest, lessThan(6), reason: 'BPM=${a.bpm}');
  });

  test('Balandlik va davomiylik mantiqiy', () async {
    final buf = _tone([440.0], 2, sr);
    final a = await AnalysisService().analyze(buf);
    expect(a.durationSec, closeTo(2.0, 0.05));
    expect(a.loudnessDbfs, lessThan(0)); // dBFS manfiy
    expect(a.peakDbfs, greaterThan(a.loudnessDbfs));
  });

  test('JSON round-trip', () {
    final a = SongAnalysis(
      bpm: 123.4,
      keyRoot: 9,
      keyMode: KeyMode.minor,
      keyConfidence: 0.5,
      loudnessDbfs: -12.3,
      peakDbfs: -1.0,
      dynamicRangeDb: 11.3,
      brightnessHz: 2200,
      energy: 0.6,
      durationSec: 180,
    );
    final b = SongAnalysis.decode(a.encode());
    expect(b.bpm, a.bpm);
    expect(b.keyName, a.keyName);
    expect(b.brightnessHz, a.brightnessHz);
  });
}
