import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

import '../models/stem_kind.dart';
import 'audio_buffer.dart';
import 'mdx_stft.dart';
import 'model_cache.dart';
import 'separation_result.dart';

/// MDX-Net (UVR) konfiguratsiyasi — assets/models/mdx.json.
class MdxConfig {
  final String inputName;
  final String outputName;
  final int nFft;
  final int hop;
  final int dimF;
  final int dimT;
  final double compensate;
  final bool primaryIsVocal;
  final int sampleRate;

  MdxConfig({
    required this.inputName,
    required this.outputName,
    required this.nFft,
    required this.hop,
    required this.dimF,
    required this.dimT,
    required this.compensate,
    required this.primaryIsVocal,
    required this.sampleRate,
  });

  factory MdxConfig.fromJson(Map<String, dynamic> j) {
    final primary = j['primaryStem'] as String? ?? 'Instrumental';
    return MdxConfig(
      inputName: j['input'] as String? ?? 'input',
      outputName: j['output'] as String? ?? 'output',
      nFft: (j['nFft'] as num).toInt(),
      hop: (j['hop'] as num?)?.toInt() ?? 1024,
      dimF: (j['dimF'] as num).toInt(),
      dimT: (j['dimT'] as num).toInt(),
      compensate: (j['compensate'] as num?)?.toDouble() ?? 1.0,
      primaryIsVocal: primary.toLowerCase().contains('vocal'),
      sampleRate: (j['sampleRate'] as num?)?.toInt() ?? 44100,
    );
  }
}

/// MDX-Net (UVR) ONNX engine: spektrogramma asosida vokal/instrumental ajratish.
///
/// Algoritm UVR `separate.py` (MDX) bilan mos:
///   - STFT (center=True, reflect padding, hann periodic) — [MdxStft]
///   - model spektrogramma (primary stem) ni bashorat qiladi
///   - ISTFT (window-envelope normalizatsiya)
///   - chunklash: har chunk chetidan `trim` kesiladi (overlap-trim)
class MdxEngine {
  static const String _onnxAsset = 'assets/models/mdx.onnx';
  static const String _jsonAsset = 'assets/models/mdx.json';

  OrtSession? _session;
  MdxConfig? _cfg;
  MdxStft? _stft;
  bool _ready = false;

  late int _trim, _chunkSize, _genSize;

  bool get isReady => _ready;

  Future<void> init() async {
    if (_ready) return;
    OrtEnv.instance.init();

    final String jsonStr;
    try {
      jsonStr = await rootBundle.loadString(_jsonAsset);
    } catch (_) {
      throw Exception('MDX konfiguratsiyasi topilmadi: $_jsonAsset');
    }
    final cfg = MdxConfig.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    _cfg = cfg;

    _stft = MdxStft(
      nFft: cfg.nFft,
      hop: cfg.hop,
      dimF: cfg.dimF,
      dimT: cfg.dimT,
    );
    _trim = _stft!.trim;
    _chunkSize = _stft!.chunkSize;
    _genSize = _chunkSize - 2 * _trim;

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
    final stft = _stft!;

    final stereo = mix.channels >= 2;
    final left = mix.samples[0];
    final right = stereo ? mix.samples[1] : mix.samples[0];
    final total = left.length;

    // Mixturani to'ldirish: [trim zeros][signal][pad+trim zeros].
    var pad = _genSize - (total % _genSize);
    if (pad == _genSize) pad = 0;
    final padded = total + pad;
    final mixLen = _trim + padded + _trim;

    final mL = Float64List(mixLen);
    final mR = Float64List(mixLen);
    for (var i = 0; i < total; i++) {
      mL[_trim + i] = left[i];
      mR[_trim + i] = right[i];
    }

    final primL = Float64List(padded);
    final primR = Float64List(padded);

    final nChunks = (padded / _genSize).ceil();
    final runOpts = OrtRunOptions();
    final spec = stft.allocSpec();
    final inputData = [spec];

    var chunk = 0;
    for (var start = 0; start < padded; start += _genSize) {
      // mixture'da segment boshlanishi (trim ofset bilan).
      stft.stft(mL, mR, start, spec);

      final input = OrtValueTensor.createTensorWithDataList(
        inputData,
        [1, 4, cfg.dimF, cfg.dimT],
      );
      final outs = await _session!
          .runAsync(runOpts, {cfg.inputName: input}, [cfg.outputName]);
      input.release();

      final pred = (outs?.first?.value as List)[0] as List; // [4][dimF][dimT]
      final wav = stft.istft(pred); // [2][chunkSize]

      final lim = math.min(_genSize, padded - start);
      for (var i = 0; i < lim; i++) {
        primL[start + i] = wav[0][_trim + i];
        primR[start + i] = wav[1][_trim + i];
      }

      for (final o in outs ?? const []) {
        o?.release();
      }
      chunk++;
      onProgress?.call((chunk / nChunks).clamp(0.0, 1.0));
      await Future<void>.delayed(Duration.zero);
    }
    runOpts.release();

    // Primary stem (kompensatsiya), ikkinchi stem = mix − primary.
    final comp = cfg.compensate;
    final pL = Float32List(total);
    final pR = Float32List(total);
    final sL = Float32List(total);
    final sR = Float32List(total);
    for (var i = 0; i < total; i++) {
      final pl = primL[i] * comp;
      final pr = primR[i] * comp;
      pL[i] = pl;
      pR[i] = pr;
      sL[i] = left[i] - pl;
      sR[i] = right[i] - pr;
    }

    onProgress?.call(1.0);
    final primary = AudioBuffer(sampleRate: cfg.sampleRate, samples: [pL, pR]);
    final secondary = AudioBuffer(sampleRate: cfg.sampleRate, samples: [sL, sR]);

    // primaryIsVocal: primary = vokal, secondary = musiqa; aks holda teskari.
    final vocal = cfg.primaryIsVocal ? primary : secondary;
    final inst = cfg.primaryIsVocal ? secondary : primary;
    return SeparationResult([
      SeparationStem(StemKind.vocals, vocal),
      SeparationStem(StemKind.instrumental, inst),
    ]);
  }

  Future<File> _materializeModel() => materializeModel(
        _onnxAsset,
        'mdx.onnx',
        notFoundMessage: 'MDX modeli topilmadi: $_onnxAsset\n'
            "assets/models/ ichiga mdx.onnx qo'shing (README).",
      );

  void dispose() {
    _session?.release();
    _session = null;
    _ready = false;
  }
}
