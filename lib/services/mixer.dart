import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'audio_buffer.dart';
import 'audio_io.dart';
import 'wav_io.dart';

/// Eksport formati.
enum MixFormat { wav, mp3 }

/// Aralashtiriladigan bitta stem: fayl yo'li + ovoz darajasi (gain).
class MixStem {
  final String path;
  final double gain;
  MixStem(this.path, this.gain);
}

/// Isolate uchun sendable parametrlar.
class _MixParams {
  final List<String> paths;
  final List<double> gains;
  final String outWavPath;
  _MixParams(this.paths, this.gains, this.outWavPath);
}

/// N ta stemni tanlangan ovoz darajalarida (gain) aralashtirib saqlaydi.
///
/// Masalan: vokal gain = 0.1 (10%), musiqa = 1.0 → vokal deyarli o'chirilgan.
class Mixer {
  /// Mixni faylga eksport qilish. WAV yoki MP3. Qaytaradi: yakuniy fayl yo'li.
  static Future<String> export({
    required List<MixStem> stems,
    required String outPathWithoutExt,
    MixFormat format = MixFormat.mp3,
  }) async {
    final wavPath = '$outPathWithoutExt.wav';

    await compute(
      _mixToWav,
      _MixParams(
        stems.map((s) => s.path).toList(),
        stems.map((s) => s.gain).toList(),
        wavPath,
      ),
    );

    if (format == MixFormat.wav) return wavPath;

    final mp3Path = '$outPathWithoutExt.mp3';
    await AudioIo.wavToMp3(wavPath, mp3Path);
    final w = File(wavPath);
    if (await w.exists()) await w.delete();
    return mp3Path;
  }
}

/// Isolate ichida: N ta WAV ni o'qib, gain bilan aralashtirib, WAV yozadi.
void _mixToWav(_MixParams p) {
  final bufs = <AudioBuffer>[];
  for (final path in p.paths) {
    bufs.add(WavIo.decode(File(path).readAsBytesSync()));
  }
  if (bufs.isEmpty) return;

  var channels = 1, frames = 0, sr = 44100;
  for (final b in bufs) {
    channels = math.max(channels, b.channels);
    frames = math.max(frames, b.frames);
    sr = b.sampleRate;
  }

  final out = List.generate(channels, (_) => Float32List(frames));

  for (var c = 0; c < channels; c++) {
    for (var i = 0; i < frames; i++) {
      var s = 0.0;
      for (var k = 0; k < bufs.length; k++) {
        final b = bufs[k];
        final ch = c < b.channels ? b.samples[c] : b.samples[0];
        if (i < ch.length) s += ch[i] * p.gains[k];
      }
      if (s > 1.0) s = 1.0;
      if (s < -1.0) s = -1.0;
      out[c][i] = s;
    }
  }

  File(p.outWavPath).writeAsBytesSync(
      WavIo.encode16(AudioBuffer(sampleRate: sr, samples: out)));
}
