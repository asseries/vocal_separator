import 'dart:math' as math;
import 'dart:typed_data';

import 'fft.dart';

/// MDX-Net uchun STFT/ISTFT (sof Dart, ONNX'siz — testlanadigan).
///
/// torch.stft/istft (center=True, reflect padding, hann periodic) semantikasini
/// takrorlaydi. Spektrogramma layout: [c*2, dimF, dimT] =
/// [ch0_re, ch0_im, ch1_re, ch1_im].
class MdxStft {
  final int nFft;
  final int hop;
  final int dimF;
  final int dimT;

  late final int trim;
  late final int chunkSize;
  late final int nBins;
  late final int paddedLen;
  late final Float64List window;
  late final Float64List winNorm;
  late final FftPlan plan;

  MdxStft({
    required this.nFft,
    required this.hop,
    required this.dimF,
    required this.dimT,
  }) {
    trim = nFft ~/ 2;
    chunkSize = hop * (dimT - 1);
    nBins = nFft ~/ 2 + 1;
    paddedLen = hop * (dimT - 1) + nFft; // = chunkSize + 2*trim

    final w = Float64List(nFft);
    for (var i = 0; i < nFft; i++) {
      w[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / nFft);
    }
    window = w;
    plan = FftPlan(nFft);

    final wsum = Float64List(paddedLen);
    for (var t = 0; t < dimT; t++) {
      final off = t * hop;
      for (var m = 0; m < nFft; m++) {
        wsum[off + m] += w[m] * w[m];
      }
    }
    final wn = Float64List(paddedLen);
    for (var i = 0; i < paddedLen; i++) {
      wn[i] = wsum[i] > 1e-10 ? 1.0 / wsum[i] : 0.0;
    }
    winNorm = wn;
  }

  /// Bo'sh kirish tenzori [4][dimF][dimT] (qayta ishlatish uchun).
  List<List<Float32List>> allocSpec() =>
      List.generate(4, (_) => List.generate(dimF, (_) => Float32List(dimT)));

  /// STFT: [mL]/[mR] (mixture) ichidan [start..start+chunkSize) segmentni olib,
  /// center=True reflect padding bilan [out] = [4][dimF][dimT] ga yozadi.
  void stft(Float64List mL, Float64List mR, int start,
      List<List<Float32List>> out) {
    final re = Float64List(nFft);
    final im = Float64List(nFft);

    for (var ch = 0; ch < 2; ch++) {
      final src = ch == 0 ? mL : mR;

      double seg(int idx) {
        final p = start + idx;
        return (p >= 0 && p < src.length) ? src[p] : 0.0;
      }

      double padded(int i) {
        if (i < trim) {
          return seg(trim - i); // chap reflect (chetni takrorlamaydi)
        } else if (i < trim + chunkSize) {
          return seg(i - trim);
        } else {
          final k = i - (trim + chunkSize);
          return seg(chunkSize - 2 - k); // o'ng reflect
        }
      }

      final reP = out[2 * ch];
      final imP = out[2 * ch + 1];
      for (var t = 0; t < dimT; t++) {
        final off = t * hop;
        for (var m = 0; m < nFft; m++) {
          re[m] = padded(off + m) * window[m];
          im[m] = 0.0;
        }
        plan.transform(re, im);
        for (var f = 0; f < dimF; f++) {
          reP[f][t] = re[f];
          imP[f][t] = im[f];
        }
      }
    }
  }

  /// ISTFT: [pred] = [4][dimF][dimT] → [2][chunkSize] to'lqin.
  List<Float64List> istft(List pred) {
    final out = [Float64List(chunkSize), Float64List(chunkSize)];
    final re = Float64List(nFft);
    final im = Float64List(nFft);

    for (var ch = 0; ch < 2; ch++) {
      final reP = pred[2 * ch] as List; // [dimF][dimT]
      final imP = pred[2 * ch + 1] as List;
      final buf = Float64List(paddedLen);

      for (var t = 0; t < dimT; t++) {
        for (var k = 0; k < nFft; k++) {
          re[k] = 0.0;
          im[k] = 0.0;
        }
        for (var f = 0; f < dimF; f++) {
          re[f] = ((reP[f] as List)[t] as num).toDouble();
          im[f] = ((imP[f] as List)[t] as num).toDouble();
        }
        // Hermitian simmetriya (dimF..Nyquist = 0).
        for (var k = 1; k < nBins - 1; k++) {
          re[nFft - k] = re[k];
          im[nFft - k] = -im[k];
        }
        im[0] = 0.0;
        if (nFft.isEven) im[nFft ~/ 2] = 0.0;

        plan.transform(re, im, inverse: true);

        final off = t * hop;
        for (var m = 0; m < nFft; m++) {
          buf[off + m] += re[m] * window[m];
        }
      }

      final o = out[ch];
      for (var i = 0; i < chunkSize; i++) {
        o[i] = buf[trim + i] * winNorm[trim + i];
      }
    }
    return out;
  }
}
