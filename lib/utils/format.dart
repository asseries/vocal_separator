/// Bayt hajmini o'qiladigan ko'rinishga (KB/MB) keltirish.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 KB';
  const kb = 1024;
  const mb = kb * 1024;
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(1)} MB';
  return '${(bytes / kb).toStringAsFixed(0)} KB';
}

/// Davomiylik mm:ss.
String formatDuration(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final h = d.inHours;
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Render (ajratish) vaqti — sekundlardan o'qiladigan ko'rinishga.
String formatRenderTime(double? seconds) {
  if (seconds == null) return '—';
  if (seconds < 60) return '${seconds.toStringAsFixed(1)} s';
  final m = (seconds / 60).floor();
  final s = (seconds % 60).round();
  return '${m}m ${s}s';
}
