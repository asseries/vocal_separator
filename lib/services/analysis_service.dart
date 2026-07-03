import 'dart:math' as math;
import 'dart:typed_data';

import '../models/song_analysis.dart';
import 'audio_buffer.dart';
import 'fft.dart';

/// Qo'shiqning sof-DSP tahlili: tempo, tonallik, balandlik, yorqinlik, energiya.
///
/// Hech qanday model talab qilmaydi — faqat signal qayta ishlash. Shu sabab
/// desktop va telefonda **bir xil** ishlaydi (FeatureTier.full).
///
/// Bir o'tishda (single pass) har bir oynaning magnitudasi hisoblanadi va
/// undan: chroma (tonallik), spektral oqim (onset → tempo), spektral markaz
/// (yorqinlik) ajratib olinadi.
class AnalysisService {
  static const int _nFft = 2048;
  static const int _hop = 512;

  /// Krumhansl–Kessler tonallik profillari (major/minor).
  static const List<double> _majorProfile = [
    6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88,
  ];
  static const List<double> _minorProfile = [
    6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17,
  ];

  /// [mix] — to'liq qo'shiq (asl miks, mono yoki stereo).
  Future<SongAnalysis> analyze(
    AudioBuffer mix, {
    void Function(double progress)? onProgress,
  }) async {
    final sr = mix.sampleRate;
    final frames = mix.frames;
    if (frames == 0) {
      throw Exception("Tahlil uchun audio bo'sh.");
    }

    // 1) Monoga yig'ish + peak/RMS (balandlik).
    final mono = Float64List(frames);
    final chans = mix.channels;
    double sumSq = 0;
    double peak = 0;
    for (var i = 0; i < frames; i++) {
      double s = 0;
      for (var c = 0; c < chans; c++) {
        s += mix.samples[c][i];
      }
      s /= chans;
      mono[i] = s;
      sumSq += s * s;
      final a = s.abs();
      if (a > peak) peak = a;
    }
    final rms = math.sqrt(sumSq / frames);
    final loudnessDbfs = _toDb(rms);
    final peakDbfs = _toDb(peak);
    final dynamicRangeDb = (peakDbfs - loudnessDbfs).clamp(0.0, 60.0);

    // 2) Oyna (Hann) + FFT rejasi (bir marta).
    final window = Float64List(_nFft);
    for (var i = 0; i < _nFft; i++) {
      window[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (_nFft - 1));
    }
    final plan = FftPlan(_nFft);
    final re = Float64List(_nFft);
    final im = Float64List(_nFft);
    final mag = Float64List(_nFft ~/ 2);
    final prevMag = Float64List(_nFft ~/ 2);

    // Yig'iladigan natijalar.
    final chroma = Float64List(12);
    double centroidNum = 0; // Σ f·|X|
    double centroidDen = 0; // Σ |X|
    final onset = <double>[]; // spektral oqim (onset envelope)

    final binHz = sr / _nFft;
    // Tonallik/markaz uchun musiqiy diapazon (~50 Hz .. 5 kHz).
    final loBin = math.max(1, (50 / binHz).floor());
    final hiBin = math.min(_nFft ~/ 2 - 1, (5000 / binHz).ceil());

    final nWin = frames <= _nFft ? 1 : ((frames - _nFft) ~/ _hop) + 1;
    var firstFrame = true;

    for (var w = 0; w < nWin; w++) {
      final start = w * _hop;
      for (var i = 0; i < _nFft; i++) {
        final idx = start + i;
        re[i] = idx < frames ? mono[idx] * window[i] : 0.0;
        im[i] = 0.0;
      }
      plan.transform(re, im, inverse: false);

      var flux = 0.0;
      for (var k = 0; k < mag.length; k++) {
        final m = math.sqrt(re[k] * re[k] + im[k] * im[k]);
        mag[k] = m;
        // Spektral oqim: faqat o'sish (onset belgisi).
        if (!firstFrame) {
          final d = m - prevMag[k];
          if (d > 0) flux += d;
        }
        if (k >= loBin && k <= hiBin) {
          final f = k * binHz;
          centroidNum += f * m;
          centroidDen += m;
          // Chroma: chastotani pitch-class ga (0..11) joylash.
          final pc = (12 * (math.log(f / 440.0) / math.ln2) + 69).round();
          chroma[((pc % 12) + 12) % 12] += m;
        }
      }
      onset.add(flux);
      prevMag.setAll(0, mag);
      firstFrame = false;

      if ((w & 511) == 0) {
        onProgress?.call(0.05 + 0.8 * (w / nWin));
        await Future<void>.delayed(Duration.zero);
      }
    }

    onProgress?.call(0.9);

    // 3) Tonallik — Krumhansl korrelyatsiyasi (24 nomzod).
    final keyResult = _detectKey(chroma);

    // 4) Tempo — onset envelope avtokorrelyatsiyasi.
    final bpm = _detectTempo(onset, sr / _hop);

    // 5) Yorqinlik (spektral markaz) va energiya.
    final brightnessHz = centroidDen > 0 ? centroidNum / centroidDen : 0.0;
    // Energiya: RMS dBFS → 0..1 (−30 dB ≈ 0, −6 dB ≈ 1).
    final energy = ((loudnessDbfs + 30) / 24).clamp(0.0, 1.0);

    onProgress?.call(1.0);

    return SongAnalysis(
      bpm: bpm,
      keyRoot: keyResult.root,
      keyMode: keyResult.mode,
      keyConfidence: keyResult.confidence,
      loudnessDbfs: loudnessDbfs,
      peakDbfs: peakDbfs,
      dynamicRangeDb: dynamicRangeDb,
      brightnessHz: brightnessHz,
      energy: energy.toDouble(),
      durationSec: frames / sr,
    );
  }

  static double _toDb(double amp) =>
      amp <= 1e-9 ? -90.0 : (20 * math.log(amp) / math.ln10);

  /// Chroma vektoriga Krumhansl profilllarini moslab eng yaxshi tonallikni topish.
  _KeyResult _detectKey(Float64List chroma) {
    var bestRoot = 0;
    var bestMode = KeyMode.major;
    var bestCorr = -2.0;
    double secondCorr = -2.0;

    for (var mode = 0; mode < 2; mode++) {
      final profile = mode == 0 ? _majorProfile : _minorProfile;
      for (var root = 0; root < 12; root++) {
        // Profilni `root` tonikaga aylantiramiz.
        final shifted = List<double>.generate(
            12, (i) => profile[((i - root) % 12 + 12) % 12]);
        final corr = _pearson(chroma, shifted);
        if (corr > bestCorr) {
          secondCorr = bestCorr;
          bestCorr = corr;
          bestRoot = root;
          bestMode = mode == 0 ? KeyMode.major : KeyMode.minor;
        } else if (corr > secondCorr) {
          secondCorr = corr;
        }
      }
    }
    // Ishonch: eng yaxshi va ikkinchi o'rin orasidagi farqdan.
    final confidence = ((bestCorr - secondCorr) * 2).clamp(0.0, 1.0);
    return _KeyResult(bestRoot, bestMode, confidence.toDouble());
  }

  static double _pearson(List<double> a, List<double> b) {
    final n = a.length;
    double ma = 0, mb = 0;
    for (var i = 0; i < n; i++) {
      ma += a[i];
      mb += b[i];
    }
    ma /= n;
    mb /= n;
    double num = 0, da = 0, db = 0;
    for (var i = 0; i < n; i++) {
      final xa = a[i] - ma;
      final xb = b[i] - mb;
      num += xa * xb;
      da += xa * xa;
      db += xb * xb;
    }
    final den = math.sqrt(da * db);
    return den <= 1e-12 ? 0.0 : num / den;
  }

  /// Onset envelope avtokorrelyatsiyasi orqali BPM (60..180 oralig'ida).
  double _detectTempo(List<double> onset, double fps) {
    final n = onset.length;
    if (n < 8) return 0.0;

    // O'rtachani ayiramiz (DC ni olib tashlash).
    double mean = 0;
    for (final v in onset) {
      mean += v;
    }
    mean /= n;
    final env = Float64List(n);
    for (var i = 0; i < n; i++) {
      env[i] = onset[i] - mean;
    }

    final minLag = math.max(2, (60 * fps / 180).floor()); // 180 BPM
    final maxLag = math.min(n - 1, (60 * fps / 60).ceil()); // 60 BPM

    var bestLag = minLag;
    var bestVal = -double.infinity;
    final corr = Float64List(maxLag + 1);
    for (var lag = minLag; lag <= maxLag; lag++) {
      double s = 0;
      for (var i = 0; i + lag < n; i++) {
        s += env[i] * env[i + lag];
      }
      corr[lag] = s;
      if (s > bestVal) {
        bestVal = s;
        bestLag = lag;
      }
    }

    // Parabolik interpolyatsiya (sub-lag aniqlik → silliq BPM).
    var lag = bestLag.toDouble();
    if (bestLag > minLag && bestLag < maxLag) {
      final y0 = corr[bestLag - 1];
      final y1 = corr[bestLag];
      final y2 = corr[bestLag + 1];
      final denom = (y0 - 2 * y1 + y2);
      if (denom.abs() > 1e-12) {
        lag += 0.5 * (y0 - y2) / denom;
      }
    }
    if (lag <= 0) return 0.0;
    return 60 * fps / lag;
  }
}

class _KeyResult {
  final int root;
  final KeyMode mode;
  final double confidence;
  _KeyResult(this.root, this.mode, this.confidence);
}
