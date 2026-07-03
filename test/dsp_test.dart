import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_separator/services/fft.dart';
import 'package:vocal_separator/services/mdx_stft.dart';

void main() {
  test('FFT forward+inverse round-trip (pow2 va Bluestein)', () {
    for (final n in [8, 1024, 6144]) {
      final rnd = math.Random(n);
      final re = Float64List(n);
      final im = Float64List(n);
      final re0 = Float64List(n);
      final im0 = Float64List(n);
      for (var i = 0; i < n; i++) {
        re[i] = re0[i] = rnd.nextDouble() * 2 - 1;
        im[i] = im0[i] = rnd.nextDouble() * 2 - 1;
      }
      final plan = FftPlan(n);
      plan.transform(re, im);
      plan.transform(re, im, inverse: true);
      var maxErr = 0.0;
      for (var i = 0; i < n; i++) {
        maxErr = math.max(maxErr, (re[i] - re0[i]).abs());
        maxErr = math.max(maxErr, (im[i] - im0[i]).abs());
      }
      expect(maxErr, lessThan(1e-6), reason: 'n=$n round-trip xatosi');
    }
  });

  test('STFT -> ISTFT band-limited signalni qayta tiklaydi', () {
    // Kichik parametrlar (tez test). dimF = nFft/2 — model bilan bir xil nisbat.
    final stft = MdxStft(nFft: 64, hop: 16, dimF: 32, dimT: 64);
    final cs = stft.chunkSize;

    final mL = Float64List(cs);
    final mR = Float64List(cs);
    for (var n = 0; n < cs; n++) {
      // Nyquist'dan past chastotalar (kesilgan bin energiyasi ~0).
      mL[n] = 0.5 * math.sin(2 * math.pi * n / 13) +
          0.3 * math.sin(2 * math.pi * n / 50);
      mR[n] = 0.4 * math.sin(2 * math.pi * n / 17);
    }

    final spec = stft.allocSpec();
    stft.stft(mL, mR, 0, spec);
    final wav = stft.istft(spec);

    // Ichki mintaqani (chetlardan nFft uzoq) solishtiramiz.
    final nFft = 64;
    var maxErrL = 0.0, maxErrR = 0.0;
    for (var i = nFft; i < cs - nFft; i++) {
      maxErrL = math.max(maxErrL, (wav[0][i] - mL[i]).abs());
      maxErrR = math.max(maxErrR, (wav[1][i] - mR[i]).abs());
    }
    expect(maxErrL, lessThan(1e-3), reason: 'chap kanal qayta tiklash');
    expect(maxErrR, lessThan(1e-3), reason: "o'ng kanal qayta tiklash");
  });
}
