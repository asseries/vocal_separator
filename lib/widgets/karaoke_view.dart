import 'package:flutter/material.dart';

import '../models/lyrics.dart';

/// YouTube-karaoke uslubidagi sinxron matn ko'rinishi.
///
/// Joriy aytilayotgan qator yoritiladi va so'z "to'ldirish" (wipe) effekti
/// bilan belgilanadi; ekran avtomatik o'sha qatorga suriladi.
class KaraokeView extends StatefulWidget {
  final List<LyricLine> lines;

  /// Joriy ijro pozitsiyasi (sekund).
  final double positionSec;

  /// Qatorga bosilganda — o'sha vaqtga o'tish (seek). Ixtiyoriy.
  final void Function(double sec)? onSeek;

  const KaraokeView({
    super.key,
    required this.lines,
    required this.positionSec,
    this.onSeek,
  });

  @override
  State<KaraokeView> createState() => _KaraokeViewState();
}

class _KaraokeViewState extends State<KaraokeView> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  int _active = -1;

  @override
  void didUpdateWidget(KaraokeView old) {
    super.didUpdateWidget(old);
    final idx = _activeIndex();
    if (idx != _active) {
      _active = idx;
      _centerActive();
    }
  }

  int _activeIndex() {
    final pos = widget.positionSec;
    var idx = -1;
    for (var i = 0; i < widget.lines.length; i++) {
      if (pos >= widget.lines[i].start) {
        idx = i;
      } else {
        break;
      }
    }
    return idx;
  }

  void _centerActive() {
    final key = _keys[_active];
    final ctx = key?.currentContext;
    if (ctx == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.4, // markazga yaqin
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeIndex();
    final accent = Theme.of(context).colorScheme.primary;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 20),
      itemCount: widget.lines.length,
      itemBuilder: (context, i) {
        final line = widget.lines[i];
        final key = _keys.putIfAbsent(i, () => GlobalKey());
        final isActive = i == active;
        final isPast = i < active;

        final Widget text;
        if (isActive) {
          // Aytilayotgan qator — "to'ldirish" (wipe) effekti.
          final span = (line.end - line.start);
          final prog = span > 0
              ? ((widget.positionSec - line.start) / span).clamp(0.0, 1.0)
              : 0.0;
          text = ShaderMask(
            shaderCallback: (rect) => LinearGradient(
              stops: [prog, prog],
              colors: [accent, Colors.white.withValues(alpha: 0.35)],
            ).createShader(rect),
            child: Text(
              line.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  color: Colors.white),
            ),
          );
        } else {
          text = Text(
            line.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              height: 1.3,
              fontWeight: FontWeight.w500,
              color: isPast
                  ? Colors.white.withValues(alpha: 0.30)
                  : Colors.white.withValues(alpha: 0.55),
            ),
          );
        }

        return Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: GestureDetector(
            onTap: widget.onSeek == null
                ? null
                : () => widget.onSeek!(line.start),
            child: text,
          ),
        );
      },
    );
  }
}
