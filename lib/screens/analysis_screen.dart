import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/project.dart';
import '../models/song_analysis.dart';
import '../services/app_controller.dart';
import '../services/style_prompt.dart';
import '../utils/format.dart';

/// Qo'shiq tahlili: style prompt (BPM, tonallik, kayfiyat, energiya).
/// Sof-DSP tahlil — har platformada bir xil ishlaydi.
class AnalysisScreen extends StatefulWidget {
  final Project project;
  final AppController controller;
  const AnalysisScreen({
    super.key,
    required this.project,
    required this.controller,
  });

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  Project get p => widget.project;

  Future<void> _analyze() async {
    await widget.controller.analyzeProject(p);
    if (mounted) setState(() {});
  }

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('$what nusxalandi'),
          duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${p.name} — tahlil')),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              if (p.analysis == null && !p.analyzing)
                _emptyCard()
              else if (p.analyzing)
                _progressCard()
              else
                ..._resultCards(p.analysis!),
            ],
          );
        },
      ),
    );
  }

  Widget _emptyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.insights_outlined, size: 56, color: Colors.grey.shade500),
            const SizedBox(height: 12),
            const Text('Style prompt tahlili',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
              'Tempo (BPM), tonallik, kayfiyat, yorqinlik va energiyani '
              "aniqlab, qo'shiq uslubining matnli tavsifini yasaydi.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _analyze,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Tahlil qilish'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progressCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            LinearProgressIndicator(
              value: p.analysisProgress > 0 ? p.analysisProgress : null,
            ),
            const SizedBox(height: 12),
            Text('Tahlil qilinmoqda ${(p.analysisProgress * 100).round()}%',
                style: TextStyle(color: Colors.grey.shade400)),
          ],
        ),
      ),
    );
  }

  List<Widget> _resultCards(SongAnalysis a) {
    final describe = StylePrompt.describeUz(a);
    final tags = StylePrompt.promptTags(a);
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Style prompt',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => _copy(describe, 'Tavsif'),
                  ),
                ],
              ),
              SelectableText(describe, style: const TextStyle(height: 1.4)),
              const Divider(height: 24),
              Row(
                children: [
                  Icon(Icons.tag, size: 16, color: Colors.grey.shade400),
                  const SizedBox(width: 6),
                  Text('AI prompt (EN)',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade400,
                          fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => _copy(tags, 'Prompt'),
                  ),
                ],
              ),
              SelectableText(tags,
                  style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                      color: Colors.grey.shade300)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      _featuresCard(a),
      const SizedBox(height: 8),
      Center(
        child: TextButton.icon(
          onPressed: _analyze,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Qayta tahlil'),
        ),
      ),
    ];
  }

  Widget _featuresCard(SongAnalysis a) {
    final items = <_Feature>[
      _Feature(Icons.speed, 'Tempo', '${a.bpm.round()} BPM'),
      _Feature(Icons.piano, 'Tonallik', a.keyName,
          sub: '${(a.keyConfidence * 100).round()}% ishonch'),
      _Feature(Icons.volume_up, 'Balandlik',
          '${a.loudnessDbfs.toStringAsFixed(1)} dB'),
      _Feature(Icons.graphic_eq, 'Dinamika',
          '${a.dynamicRangeDb.toStringAsFixed(1)} dB'),
      _Feature(Icons.brightness_5, 'Yorqinlik', '${a.brightnessHz.round()} Hz'),
      _Feature(Icons.bolt, 'Energiya', '${(a.energy * 100).round()}%'),
      _Feature(Icons.timer_outlined, 'Davomiyligi',
          formatDuration(Duration(seconds: a.durationSec.round()))),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(children: [for (final f in items) _featureTile(f)]),
      ),
    );
  }

  Widget _featureTile(_Feature f) {
    return SizedBox(
      width: 160,
      child: ListTile(
        dense: true,
        leading: Icon(f.icon, size: 20),
        title: Text(f.value,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        subtitle: Text(f.sub == null ? f.label : '${f.label} • ${f.sub}',
            style: const TextStyle(fontSize: 11)),
      ),
    );
  }
}

class _Feature {
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  _Feature(this.icon, this.label, this.value, {this.sub});
}
