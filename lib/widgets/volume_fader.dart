import 'package:flutter/material.dart';

/// Vertikal ovoz fader'i: stem nomi, foiz va vertikal slider.
class VolumeFader extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  /// 0.0 .. 1.0
  final double value;
  final ValueChanged<double> onChanged;

  /// Ixtiyoriy ikkilamchi matn (masalan fayl hajmi).
  final String? subtitle;

  const VolumeFader({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round();
    final muted = value <= 0.001;
    return Expanded(
      child: Column(
        children: [
          Text(
            '$pct%',
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RotatedBox(
              quarterTurns: 3,
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 8,
                  activeTrackColor: color,
                  inactiveTrackColor: color.withValues(alpha: 0.15),
                  thumbColor: color,
                  overlayColor: color.withValues(alpha: 0.2),
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 12),
                ),
                child: Slider(
                  value: value,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          IconButton(
            onPressed: () => onChanged(muted ? 1.0 : 0.0),
            icon: Icon(
              muted ? Icons.volume_off : icon,
              color: muted ? Colors.grey : color,
            ),
            tooltip: muted ? 'Yoqish' : "O'chirish",
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
        ],
      ),
    );
  }
}
