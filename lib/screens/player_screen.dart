import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/project.dart';
import '../models/separation_engine.dart';
import '../models/stem_kind.dart';
import '../services/app_controller.dart';
import '../services/mixer.dart';
import '../services/reveal.dart';
import '../services/settings_service.dart';
import '../services/stem_player.dart';
import '../services/storage_service.dart';
import '../utils/format.dart';
import '../widgets/volume_fader.dart';
import 'analysis_screen.dart';

class PlayerScreen extends StatefulWidget {
  final Project project;
  final AppController controller;
  const PlayerScreen({
    super.key,
    required this.project,
    required this.controller,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final StemPlayer _player = StemPlayer();
  bool _loading = true;
  String? _error;
  final List<int> _sizes = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await _player.load(widget.project.stems);
      for (final s in widget.project.stems) {
        _sizes.add(File(s.path).existsSync() ? File(s.path).lengthSync() : 0);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<MixFormat?> _askFormat() {
    final stems = _player.stems;
    final summary = [
      for (var i = 0; i < stems.length; i++)
        '${stems[i].kind.label} ${(_player.volumeOf(i) * 100).round()}%'
    ].join('  •  ');
    return showModalBottomSheet<MixFormat>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Joriy miksni saqlash',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(summary,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey)),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.audiotrack),
              title: const Text('MP3 (kichik hajm)'),
              onTap: () => Navigator.pop(ctx, MixFormat.mp3),
            ),
            ListTile(
              leading: const Icon(Icons.graphic_eq),
              title: const Text('WAV (yuqori sifat)'),
              onTap: () => Navigator.pop(ctx, MixFormat.wav),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Ajratilgan qismlar (stem fayllar) joylashgan papkani ochadi.
  Future<void> _openStemsFolder() async {
    final stems = widget.project.stems;
    if (stems.isEmpty) return;
    final dir = File(stems.first.path).parent.path;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Reveal.openDir(dir);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Papka ochilmadi: $e')));
    }
  }

  Future<void> _save() async {
    final format = await _askFormat();
    if (format == null || !mounted) return;

    final settings = SettingsService.instance;
    var targetDir = settings.defaultExportDir;
    if (targetDir == null || !await Directory(targetDir).exists()) {
      targetDir = await FilePicker.getDirectoryPath(
        dialogTitle: 'Saqlash papkasini tanlang',
      );
      if (targetDir == null) return;
      await settings.setDefaultExportDir(targetDir);
    }
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Saqlanmoqda...')));
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
      final name = '${StorageService.safeName(widget.project.name)}_mix_$stamp';
      final mixStems = [
        for (var i = 0; i < _player.stems.length; i++)
          MixStem(_player.stems[i].path, _player.volumeOf(i)),
      ];
      final out = await Mixer.export(
        stems: mixStems,
        outPathWithoutExt: '$targetDir/$name',
        format: format,
      );
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Saqlandi: ${out.split('/').last}'),
          duration: const Duration(seconds: 5),
          action: Reveal.supported
              ? SnackBarAction(
                  label: 'Ochish',
                  onPressed: () => Reveal.revealFile(out),
                )
              : null,
        ),
      );
    } catch (e) {
      messenger.clearSnackBars();
      messenger.showSnackBar(SnackBar(content: Text('Xato: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.project.name),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AnalysisScreen(
                  project: widget.project,
                  controller: widget.controller,
                ),
              ),
            ),
            icon: const Icon(Icons.insights_outlined),
            tooltip: 'Tahlil (style prompt)',
          ),
          if (Reveal.supported && widget.project.stems.isNotEmpty)
            IconButton(
              onPressed: _openStemsFolder,
              icon: const Icon(Icons.folder_open_outlined),
              tooltip: 'Qismlar papkasini ochish',
            ),
          if (!_loading && _error == null)
            IconButton(
              onPressed: _save,
              icon: const Icon(Icons.save_alt),
              tooltip: 'Saqlash',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Yuklashda xato:\n$_error',
                        textAlign: TextAlign.center),
                  ),
                )
              : _buildPlayer(context),
    );
  }

  Widget _buildPlayer(BuildContext context) {
    return ListenableBuilder(
      listenable: _player,
      builder: (context, _) {
        final pos = _player.position;
        final dur = _player.duration;
        final maxMs =
            dur.inMilliseconds == 0 ? 1.0 : dur.inMilliseconds.toDouble();
        final posMs = pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

        return Column(
          children: [
            _infoBar(),
            const SizedBox(height: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < _player.stems.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      VolumeFader(
                        label: _player.stems[i].kind.label,
                        icon: _player.stems[i].kind.icon,
                        color: _player.stems[i].kind.color,
                        value: _player.volumeOf(i),
                        subtitle:
                            i < _sizes.length ? formatBytes(_sizes[i]) : null,
                        onChanged: (v) => _player.setVolume(i, v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  Slider(
                    value: posMs.clamp(0, maxMs),
                    max: maxMs,
                    onChanged: (v) =>
                        _player.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(formatDuration(pos)),
                        Text(formatDuration(dur)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.large(
              onPressed: _player.togglePlay,
              child: Icon(_player.isPlaying ? Icons.pause : Icons.play_arrow,
                  size: 40),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  /// Yuqori ma'lumot paneli: model, qism soni, render vaqti.
  Widget _infoBar() {
    final p = widget.project;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _infoItem(Icons.memory, 'Model', p.engine.short, p.engine.color),
          _infoItem(Icons.layers_outlined, 'Qism', '${p.stems.length}', null),
          _infoItem(Icons.timer_outlined, 'Render',
              formatRenderTime(p.renderSeconds), null),
        ],
      ),
    );
  }

  Widget _infoItem(IconData icon, String label, String value, Color? color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: color ?? Colors.grey.shade400),
            const SizedBox(width: 4),
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: color ?? Colors.white)),
          ],
        ),
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      ],
    );
  }
}
