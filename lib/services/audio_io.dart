import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';

import 'audio_buffer.dart';
import 'wav_io.dart';

/// FFmpeg orqali har qanday formatni (mp3/m4a/flac/ogg...) dekodlash
/// va mikslarni MP3 ga eksport qilish.
class AudioIo {
  /// Kiruvchi audioni belgilangan namuna chastotasi/kanallarda
  /// float PCM bufferga dekodlash.
  static Future<AudioBuffer> decode(
    String inputPath, {
    int sampleRate = 44100,
    int channels = 2,
  }) async {
    final tmp = await getTemporaryDirectory();
    // Sandbox'da papka hali yaratilmagan bo'lishi mumkin.
    if (!await tmp.exists()) await tmp.create(recursive: true);
    final wavPath =
        '${tmp.path}/decode_${DateTime.now().microsecondsSinceEpoch}.wav';

    final args = [
      '-y',
      '-i', inputPath,
      '-vn', // muqova rasmi (attached picture) ni tashlash
      '-map', '0:a:0', // faqat birinchi audio oqim
      '-ar', '$sampleRate',
      '-ac', '$channels',
      '-c:a', 'pcm_f32le',
      '-f', 'wav',
      wavPath,
    ];

    final session = await FFmpegKit.executeWithArguments(args);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      final log = await session.getAllLogsAsString();
      throw Exception('Dekodlash xatosi (ffmpeg):\n$log');
    }

    try {
      final buf = await WavIo.read(wavPath);
      return buf;
    } finally {
      final f = File(wavPath);
      if (await f.exists()) await f.delete();
    }
  }

  /// Whisper uchun: 16 kHz, mono, 16-bit PCM WAV ga aylantirish.
  static Future<void> toWavMono16k(String inputPath, String outPath) async {
    final args = [
      '-y',
      '-i', inputPath,
      '-vn',
      '-ac', '1',
      '-ar', '16000',
      '-c:a', 'pcm_s16le',
      '-f', 'wav',
      outPath,
    ];
    final session = await FFmpegKit.executeWithArguments(args);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      final log = await session.getAllLogsAsString();
      throw Exception('16kHz konvertatsiya xatosi:\n$log');
    }
  }

  /// WAV faylni MP3 ga aylantirish (eksport sifati ~192kbps).
  static Future<void> wavToMp3(String wavPath, String mp3Path,
      {int bitrateKbps = 192}) async {
    final args = [
      '-y',
      '-i', wavPath,
      '-c:a', 'libmp3lame',
      '-b:a', '${bitrateKbps}k',
      mp3Path,
    ];
    final session = await FFmpegKit.executeWithArguments(args);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      final log = await session.getAllLogsAsString();
      throw Exception('MP3 eksport xatosi:\n$log');
    }
  }
}
