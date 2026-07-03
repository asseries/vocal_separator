import 'dart:math' as math;
import 'dart:typed_data';

/// Ixtiyoriy uzunlikdagi kompleks FFT uchun **qayta ishlatiladigan reja**.
///
/// Twiddle/chirp jadvallari bir marta hisoblanadi (MDX da FFT minglab marta
/// chaqiriladi). 2 ning darajasi → radix-2; aks holda Bluestein.
class FftPlan {
  final int n;

  // Radix-2 (pow2) uchun.
  late final bool _isPow2;
  late final Int32List _rev;
  late final Float64List _cosTab; // har bosqich uchun twiddle
  late final Float64List _sinTab;

  // Bluestein uchun.
  late final int _m;
  late final Float64List _chirpCos;
  late final Float64List _chirpSin;
  late final Float64List _bRe; // oldindan FFT qilingan
  late final Float64List _bIm;
  late final FftPlan _mPlan; // m (pow2) uchun ichki reja

  FftPlan(this.n) {
    _isPow2 = (n & (n - 1)) == 0 && n > 0;
    if (_isPow2) {
      _buildPow2();
    } else {
      _buildBluestein();
    }
  }

  void _buildPow2() {
    _rev = Int32List(n);
    for (var i = 1, j = 0; i < n; i++) {
      var bit = n >> 1;
      for (; (j & bit) != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      _rev[i] = j;
    }
    // Bosqichlar uchun twiddle (forward; teskari = conjugate).
    final cos = <double>[];
    final sin = <double>[];
    for (var len = 2; len <= n; len <<= 1) {
      final ang = -2 * math.pi / len;
      for (var k = 0; k < len ~/ 2; k++) {
        cos.add(math.cos(ang * k));
        sin.add(math.sin(ang * k));
      }
    }
    _cosTab = Float64List.fromList(cos);
    _sinTab = Float64List.fromList(sin);
  }

  void _buildBluestein() {
    var m = 1;
    while (m < 2 * n - 1) {
      m <<= 1;
    }
    _m = m;
    _mPlan = FftPlan(m);

    _chirpCos = Float64List(n);
    _chirpSin = Float64List(n);
    for (var k = 0; k < n; k++) {
      final j = (k * k) % (2 * n);
      final ang = math.pi * j / n; // forward belgi: exp(-i ang) → conj
      _chirpCos[k] = math.cos(ang);
      _chirpSin[k] = math.sin(ang);
    }

    _bRe = Float64List(m);
    _bIm = Float64List(m);
    // b[k] = exp(i pi k^2/n); simmetrik kengaytirilgan.
    _bRe[0] = _chirpCos[0];
    _bIm[0] = _chirpSin[0];
    for (var k = 1; k < n; k++) {
      _bRe[k] = _chirpCos[k];
      _bIm[k] = _chirpSin[k];
      _bRe[m - k] = _chirpCos[k];
      _bIm[m - k] = _chirpSin[k];
    }
    _mPlan._fftPow2(_bRe, _bIm, false);
  }

  /// In-place FFT. Teskarida natija n ga bo'linadi.
  void transform(Float64List re, Float64List im, {bool inverse = false}) {
    if (n == 0) return;
    if (_isPow2) {
      _fftPow2(re, im, inverse);
    } else {
      _bluestein(re, im, inverse);
    }
    if (inverse) {
      for (var i = 0; i < n; i++) {
        re[i] /= n;
        im[i] /= n;
      }
    }
  }

  void _fftPow2(Float64List re, Float64List im, bool inverse) {
    for (var i = 0; i < n; i++) {
      final j = _rev[i];
      if (i < j) {
        var t = re[i]; re[i] = re[j]; re[j] = t;
        t = im[i]; im[i] = im[j]; im[j] = t;
      }
    }
    final sgn = inverse ? -1.0 : 1.0; // jadval forward; teskari = conj
    var idx = 0;
    for (var len = 2; len <= n; len <<= 1) {
      final half = len ~/ 2;
      for (var i = 0; i < n; i += len) {
        for (var k = 0; k < half; k++) {
          final wRe = _cosTab[idx + k];
          final wIm = sgn * _sinTab[idx + k];
          final a = i + k;
          final b = i + k + half;
          final tRe = re[b] * wRe - im[b] * wIm;
          final tIm = re[b] * wIm + im[b] * wRe;
          re[b] = re[a] - tRe;
          im[b] = im[a] - tIm;
          re[a] += tRe;
          im[a] += tIm;
        }
      }
      idx += half;
    }
  }

  void _bluestein(Float64List re, Float64List im, bool inverse) {
    final m = _m;
    final aRe = Float64List(m);
    final aIm = Float64List(m);
    // forward: a[k] = x[k]*conj(chirp);  inverse: chirp belgisi teskari.
    final cs = inverse ? -1.0 : 1.0;
    for (var k = 0; k < n; k++) {
      final cc = _chirpCos[k];
      final ss = cs * _chirpSin[k];
      // conj(chirp) = exp(+i ang) forward holatda? Bluestein: a=x*exp(-i ang)
      // forward ang_belgi: -, demak conj => +; biz cc,ss ni shunga moslaymiz.
      aRe[k] = re[k] * cc + im[k] * ss;
      aIm[k] = -re[k] * ss + im[k] * cc;
    }
    _mPlan._fftPow2(aRe, aIm, false);

    // b spektri: forward uchun _bRe/_bIm; inverse uchun uning konjugati.
    if (!inverse) {
      for (var i = 0; i < m; i++) {
        final r = aRe[i] * _bRe[i] - aIm[i] * _bIm[i];
        final ii = aRe[i] * _bIm[i] + aIm[i] * _bRe[i];
        aRe[i] = r;
        aIm[i] = ii;
      }
    } else {
      for (var i = 0; i < m; i++) {
        final r = aRe[i] * _bRe[i] + aIm[i] * _bIm[i];
        final ii = -aRe[i] * _bIm[i] + aIm[i] * _bRe[i];
        aRe[i] = r;
        aIm[i] = ii;
      }
    }

    _mPlan._fftPow2(aRe, aIm, true);
    for (var i = 0; i < m; i++) {
      aRe[i] /= m;
      aIm[i] /= m;
    }

    for (var k = 0; k < n; k++) {
      final cc = _chirpCos[k];
      final ss = cs * _chirpSin[k];
      re[k] = aRe[k] * cc + aIm[k] * ss;
      im[k] = -aRe[k] * ss + aIm[k] * cc;
    }
  }
}
