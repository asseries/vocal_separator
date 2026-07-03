import '../models/stem_kind.dart';
import 'audio_buffer.dart';

/// Bitta ajratilgan qism (xotirada).
class SeparationStem {
  final StemKind kind;
  final AudioBuffer buffer;
  SeparationStem(this.kind, this.buffer);
}

/// Ajratish natijasi: bir yoki bir nechta stem.
class SeparationResult {
  final List<SeparationStem> stems;
  SeparationResult(this.stems);

  AudioBuffer? byKind(StemKind k) {
    for (final s in stems) {
      if (s.kind == k) return s.buffer;
    }
    return null;
  }
}
