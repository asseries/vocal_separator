import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../models/project.dart';

/// N ta stemni bir vaqtda, sinxron o'ynatadi. Har bir stemning ovozi
/// alohida boshqariladi (fader).
///
/// Sinxronlik uchun "voice group" ishlatiladi: play/pause/seek butun
/// guruhga qo'llanadi, volume esa har bir handle uchun alohida.
class StemPlayer extends ChangeNotifier {
  final SoLoud _soloud = SoLoud.instance;

  List<StemRef> stems = [];
  final List<AudioSource> _sources = [];
  final List<SoundHandle> _handles = [];
  SoundHandle? _group;
  List<double> _volumes = [];

  Timer? _ticker;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  bool get isPlaying => _isPlaying;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isLoaded => _sources.isNotEmpty;
  int get stemCount => stems.length;
  double volumeOf(int i) => (i >= 0 && i < _volumes.length) ? _volumes[i] : 1.0;

  Future<void> ensureEngine() async {
    if (!_soloud.isInitialized) await _soloud.init();
  }

  /// Stemlarni yuklash.
  Future<void> load(List<StemRef> newStems) async {
    await ensureEngine();
    await _unloadInternal();

    stems = List.of(newStems);
    _volumes = List.filled(stems.length, 1.0);

    var maxLen = Duration.zero;
    for (final s in stems) {
      final src = await _soloud.loadFile(s.path);
      _sources.add(src);
      final len = _soloud.getLength(src);
      if (len > maxLen) maxLen = len;
    }
    _duration = maxLen;
    _position = Duration.zero;
    _isPlaying = false;
    notifyListeners();
  }

  bool get _handlesValid =>
      _handles.length == _sources.length &&
      _handles.isNotEmpty &&
      _handles.every((h) => _soloud.getIsValidVoiceHandle(h));

  void _spawnHandles(Duration startAt) {
    _handles.clear();
    for (var i = 0; i < _sources.length; i++) {
      _handles.add(_soloud.play(_sources[i], volume: _volumes[i], paused: true));
    }
    _group = _soloud.createVoiceGroup();
    _soloud.addVoicesToGroup(_group!, _handles);
    if (startAt > Duration.zero) _soloud.seek(_group!, startAt);
  }

  Future<void> play() async {
    if (!isLoaded) return;
    if (!_handlesValid) {
      final start = _position >= _duration ? Duration.zero : _position;
      _spawnHandles(start);
    }
    _soloud.setPause(_group!, false);
    _isPlaying = true;
    _startTicker();
    notifyListeners();
  }

  Future<void> pause() async {
    if (_handlesValid) _soloud.setPause(_group!, true);
    _isPlaying = false;
    _stopTicker();
    notifyListeners();
  }

  Future<void> togglePlay() => _isPlaying ? pause() : play();

  Future<void> seek(Duration to) async {
    var t = to;
    if (t < Duration.zero) t = Duration.zero;
    if (t > _duration) t = _duration;
    _position = t;
    if (_handlesValid) _soloud.seek(_group!, t);
    notifyListeners();
  }

  /// i-stem ovozini o'zgartirish (0..1).
  void setVolume(int i, double v) {
    if (i < 0 || i >= _volumes.length) return;
    _volumes[i] = v.clamp(0.0, 1.0);
    if (i < _handles.length && _soloud.getIsValidVoiceHandle(_handles[i])) {
      _soloud.setVolume(_handles[i], _volumes[i]);
    }
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!_handlesValid) return;
      final p = _soloud.getPosition(_handles.first);
      _position = p;
      if (_duration > Duration.zero && p >= _duration) {
        _onEnded();
        return;
      }
      notifyListeners();
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _onEnded() {
    _stopTicker();
    _isPlaying = false;
    _position = _duration;
    notifyListeners();
  }

  Future<void> _unloadInternal() async {
    _stopTicker();
    _isPlaying = false;
    _group = null;
    _handles.clear();
    for (final src in _sources) {
      await _soloud.disposeSource(src);
    }
    _sources.clear();
  }

  @override
  void dispose() {
    _unloadInternal();
    super.dispose();
  }
}
