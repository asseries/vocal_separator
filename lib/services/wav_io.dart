import 'dart:io';
import 'dart:typed_data';

import 'audio_buffer.dart';

/// Minimal WAV (RIFF) o'qish/yozish.
///
/// O'qish: PCM 16-bit (1) va IEEE float 32-bit (3) ni qo'llab-quvvatlaydi.
/// Yozish: 16-bit PCM (pleyer/eksport uchun keng mosligi bois).
class WavIo {
  /// WAV faylni planar float bufferga o'qish.
  static Future<AudioBuffer> read(String path) async {
    final bytes = await File(path).readAsBytes();
    return decode(bytes);
  }

  static AudioBuffer decode(Uint8List bytes) {
    final bd = ByteData.sublistView(bytes);
    if (bytes.length < 12 ||
        _tag(bytes, 0) != 'RIFF' ||
        _tag(bytes, 8) != 'WAVE') {
      throw const FormatException('WAV emas (RIFF/WAVE topilmadi)');
    }

    int fmtFormat = 1, channels = 2, sampleRate = 44100, bitsPerSample = 16;
    int dataOffset = -1, dataLen = 0;

    int pos = 12;
    while (pos + 8 <= bytes.length) {
      final id = _tag(bytes, pos);
      final size = bd.getUint32(pos + 4, Endian.little);
      final body = pos + 8;
      if (id == 'fmt ') {
        fmtFormat = bd.getUint16(body, Endian.little);
        channels = bd.getUint16(body + 2, Endian.little);
        sampleRate = bd.getUint32(body + 4, Endian.little);
        bitsPerSample = bd.getUint16(body + 14, Endian.little);
      } else if (id == 'data') {
        dataOffset = body;
        dataLen = size;
      }
      // Chunklar juft bayt bilan tekislanadi.
      pos = body + size + (size.isOdd ? 1 : 0);
    }

    if (dataOffset < 0) throw const FormatException('data chunk topilmadi');
    if (dataOffset + dataLen > bytes.length) {
      dataLen = bytes.length - dataOffset; // himoya
    }

    final bytesPerSample = bitsPerSample ~/ 8;
    final frameSize = bytesPerSample * channels;
    final frames = frameSize == 0 ? 0 : dataLen ~/ frameSize;

    final out = List.generate(channels, (_) => Float32List(frames));

    for (var i = 0; i < frames; i++) {
      final base = dataOffset + i * frameSize;
      for (var c = 0; c < channels; c++) {
        final s = base + c * bytesPerSample;
        double v;
        if (fmtFormat == 3 && bitsPerSample == 32) {
          v = bd.getFloat32(s, Endian.little);
        } else if (bitsPerSample == 16) {
          v = bd.getInt16(s, Endian.little) / 32768.0;
        } else if (bitsPerSample == 24) {
          final b0 = bytes[s], b1 = bytes[s + 1], b2 = bytes[s + 2];
          var val = b0 | (b1 << 8) | (b2 << 16);
          if (val & 0x800000 != 0) val |= ~0xFFFFFF; // belgili kengaytirish
          v = val / 8388608.0;
        } else if (bitsPerSample == 32) {
          v = bd.getInt32(s, Endian.little) / 2147483648.0;
        } else {
          v = 0;
        }
        out[c][i] = v;
      }
    }
    return AudioBuffer(sampleRate: sampleRate, samples: out);
  }

  /// Planar float bufferni 16-bit PCM WAV sifatida yozish.
  static Future<void> write(String path, AudioBuffer buf) async {
    final bytes = encode16(buf);
    await File(path).writeAsBytes(bytes, flush: true);
  }

  static Uint8List encode16(AudioBuffer buf) {
    final channels = buf.channels;
    final frames = buf.frames;
    final sampleRate = buf.sampleRate;
    const bitsPerSample = 16;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final byteRate = sampleRate * blockAlign;
    final dataLen = frames * blockAlign;

    final out = Uint8List(44 + dataLen);
    final bd = ByteData.sublistView(out);

    void writeTag(int off, String s) {
      for (var i = 0; i < 4; i++) {
        out[off + i] = s.codeUnitAt(i);
      }
    }

    writeTag(0, 'RIFF');
    bd.setUint32(4, 36 + dataLen, Endian.little);
    writeTag(8, 'WAVE');
    writeTag(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little); // PCM
    bd.setUint16(22, channels, Endian.little);
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, byteRate, Endian.little);
    bd.setUint16(32, blockAlign, Endian.little);
    bd.setUint16(34, bitsPerSample, Endian.little);
    writeTag(36, 'data');
    bd.setUint32(40, dataLen, Endian.little);

    var o = 44;
    for (var i = 0; i < frames; i++) {
      for (var c = 0; c < channels; c++) {
        var v = buf.samples[c][i];
        if (v > 1.0) v = 1.0;
        if (v < -1.0) v = -1.0;
        bd.setInt16(o, (v * 32767).round(), Endian.little);
        o += 2;
      }
    }
    return out;
  }

  static String _tag(Uint8List b, int off) =>
      String.fromCharCodes(b.sublist(off, off + 4));
}
