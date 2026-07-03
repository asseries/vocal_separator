import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import '../models/stem_kind.dart';
import 'audio_buffer.dart';
import 'model_cache.dart';
import 'separation_result.dart';

/// Demucs model konfiguratsiyasi (assets/models/htdemucs.json).
class _DemucsConfig {
  final String inputName;
  final String outputName;
  final int sampleRate;
  final int segmentSamples;
  final double overlap;
  final List<String> stems;
  final int vocalIndex;

  _DemucsConfig({
    required this.inputName,
    required this.outputName,
    required this.sampleRate,
    required this.segmentSamples,
    required this.overlap,
    required this.stems,
    required this.vocalIndex,
  });

  factory _DemucsConfig.fromJson(Map<String, dynamic> j) {
    final stems = (j['stems'] as List).map((e) => e.toString()).toList();
    final vi = j['vocalIndex'] is int
        ? j['vocalIndex'] as int
        : stems.indexOf('vocals');
    return _DemucsConfig(
      inputName: j['input'] as String? ?? 'mix',
      outputName: j['output'] as String? ?? 'stems',
      sampleRate: (j['sampleRate'] as num?)?.toInt() ?? 44100,
      segmentSamples: (j['segmentSamples'] as num).toInt(),
      overlap: (j['overlap'] as num?)?.toDouble() ?? 0.25,
      stems: stems,
      vocalIndex: vi < 0 ? stems.length - 1 : vi,
    );
  }
}

/// Demucs (htdemucs) ONNX engine.
///
/// Yondashuv (Demucs `--two-stems=vocals` bilan bir xil):
///   - faqat **vocal** stemini hisoblaymiz,
///   - instrumental = original mix − vocal.
class DemucsEngine {
  static const String _onnxAsset = 'assets/models/htdemucs.onnx';
  static const String _jsonAsset = 'assets/models/htdemucs.json';

  OrtSession? _session;
  _DemucsConfig? _cfg;
  bool _ready = false;

  bool get isReady => _ready;

  /// Modelni yuklash. Model topilmasa Exception tashlaydi (do'stona xabar bilan).
  Future<void> init() async {
    if (_ready) return;
    OrtEnv.instance.init();
    final String jsonStr;
    try {
      jsonStr = await rootBundle.loadString(_jsonAsset);
    } catch (_) {
      throw Exception('Demucs konfiguratsiyasi topilmadi: $_jsonAsset');
    }
    _cfg = _DemucsConfig.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);

    final modelFile = await _materializeModel();
    final opts = OrtSessionOptions()..setIntraOpNumThreads(2);
    _session = OrtSession.fromFile(modelFile, opts);
    _ready = true;
  }

  Future<SeparationResult> separate(
    AudioBuffer mix, {
    void Function(double progress)? onProgress,
  }) async {
    await init();
    final cfg = _cfg!;

    final mono = mix.channels == 1;
    final left = mix.samples[0];
    final right = mono ? mix.samples[0] : mix.samples[1];
    final total = left.length;
    final L = cfg.segmentSamples;
    final stride = (L * (1 - cfg.overlap)).round().clamp(1, L);

    final weight = _triangularWindow(L);
    final nStems = cfg.stems.length; // odatda 4: drums, bass, other, vocals
    // Har bir stem uchun [2][total] akkumulyator.
    final acc = List.generate(
        nStems, (_) => [Float32List(total), Float32List(total)]);
    final wSum = Float32List(total);

    final segments = total <= L ? 1 : ((total - L) / stride).ceil() + 1;
    final runOpts = OrtRunOptions();

    var done = 0;
    for (var s = 0; s < total; s += stride) {
      final cl = Float32List(L);
      final cr = Float32List(L);
      final n = (s + L <= total) ? L : (total - s);
      cl.setRange(0, n, left, s);
      cr.setRange(0, n, right, s);

      final input = OrtValueTensor.createTensorWithDataList(
        [
          [cl, cr]
        ],
        [1, 2, L],
      );

      final outs = await _session!
          .runAsync(runOpts, {cfg.inputName: input}, [cfg.outputName]);
      input.release();

      final out = outs?.first;
      final nested = out?.value as List; // [1][stems][2][L]
      final stemsList = nested[0] as List;

      for (var si = 0; si < nStems; si++) {
        final st = stemsList[si] as List; // [2][L]
        final aL = st[0] as List;
        final aR = (st.length > 1 ? st[1] : st[0]) as List;
        final accL = acc[si][0];
        final accR = acc[si][1];
        for (var i = 0; i < n; i++) {
          final pos = s + i;
          final w = weight[i];
          accL[pos] += (aL[i] as num).toDouble() * w;
          accR[pos] += (aR[i] as num).toDouble() * w;
        }
      }
      for (var i = 0; i < n; i++) {
        wSum[s + i] += weight[i];
      }

      for (final o in outs ?? const []) {
        o?.release();
      }

      done++;
      onProgress?.call((done / segments).clamp(0.0, 1.0));
      await Future<void>.delayed(Duration.zero);
      if (s + L >= total) break;
    }
    runOpts.release();

    // Normalizatsiya (overlap-add) va har bir stemni qaytarish.
    final result = <SeparationStem>[];
    for (var si = 0; si < nStems; si++) {
      final outL = Float32List(total);
      final outR = Float32List(total);
      for (var i = 0; i < total; i++) {
        final w = wSum[i];
        if (w > 0) {
          outL[i] = acc[si][0][i] / w;
          outR[i] = acc[si][1][i] / w;
        }
      }
      result.add(SeparationStem(
        StemKindInfo.fromName(cfg.stems[si]),
        AudioBuffer(sampleRate: cfg.sampleRate, samples: [outL, outR]),
      ));
    }

    onProgress?.call(1.0);
    return SeparationResult(result);
  }

  static Float32List _triangularWindow(int n) {
    final w = Float32List(n);
    final half = n ~/ 2;
    for (var i = 0; i < n; i++) {
      w[i] = (i < half ? (i + 1) : (n - i)).toDouble();
    }
    var maxV = 0.0;
    for (final v in w) {
      if (v > maxV) maxV = v;
    }
    if (maxV > 0) {
      for (var i = 0; i < n; i++) {
        w[i] = w[i] / maxV;
      }
    }
    return w;
  }

  Future<File> _materializeModel() => materializeModel(
        _onnxAsset,
        'htdemucs.onnx',
        notFoundMessage: 'Demucs modeli topilmadi: $_onnxAsset\n'
            'tool/export_demucs_onnx.py orqali htdemucs.onnx yarating va '
            'assets/models/ ichiga joylang.',
      );

  void dispose() {
    _session?.release();
    _session = null;
    _ready = false;
  }
}
