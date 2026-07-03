import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/project.dart';
import '../models/separation_engine.dart';
import '../services/app_controller.dart';
import '../utils/format.dart';
import 'player_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppController controller;
  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.loadProjects();
  }

  Future<void> _import() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus', 'wma', 'aiff', 'alac',
      ],
    );
    final path = result?.files.single.path;
    if (path == null) return;
    await c.importAndSeparate(path);
  }

  void _open(Project p) {
    if (!p.isReady) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(project: p, controller: c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vocal Separator'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Sozlamalar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _import,
        icon: const Icon(Icons.add),
        label: const Text("Qo'shiq qo'shish"),
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.isLoaded) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            children: [
              _EngineSelector(
                selected: c.selectedEngine,
                onChanged: c.setEngine,
              ),
              Expanded(
                child: c.projects.isEmpty
                    ? const _EmptyState()
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                        itemCount: c.projects.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _ProjectTile(
                          project: c.projects[i],
                          onTap: _open,
                          onDelete: c.deleteProject,
                          onRetry: c.retrySeparation,
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.library_music_outlined,
              size: 72, color: Colors.grey.shade600),
          const SizedBox(height: 16),
          const Text("Hali qo'shiq yo'q",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(
            "Pastdagi tugma orqali qo'shiq qo'shing.\n"
            'Ilova uni vokal va musiqaga ajratadi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}

/// Yangi loyihalar uchun model (engine) tanlash paneli.
class _EngineSelector extends StatelessWidget {
  final SeparationEngine selected;
  final ValueChanged<SeparationEngine> onChanged;
  const _EngineSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text('Ajratish modeli',
                style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
          SegmentedButton<SeparationEngine>(
            segments: SeparationEngine.values
                .map((e) => ButtonSegment(value: e, label: Text(e.label)))
                .toList(),
            selected: {selected},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onChanged(s.first),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Text(selected.description,
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// Loyiha qaysi model bilan ajratilganini ko'rsatuvchi rangli belgi.
class _EngineBadge extends StatelessWidget {
  final SeparationEngine engine;
  const _EngineBadge({required this.engine});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: engine.color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: engine.color.withValues(alpha: 0.5)),
      ),
      child: Text(
        engine.short,
        style: TextStyle(
            color: engine.color,
            fontSize: 11,
            fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ProjectTile extends StatelessWidget {
  final Project project;
  final void Function(Project) onTap;
  final Future<void> Function(Project) onDelete;
  final Future<void> Function(Project) onRetry;
  const _ProjectTile({
    required this.project,
    required this.onTap,
    required this.onDelete,
    required this.onRetry,
  });

  Future<void> _showError(BuildContext context) async {
    final msg = project.errorMessage ?? "Noma'lum xato";
    final messenger = ScaffoldMessenger.of(context);
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajratishda xato'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            // Belgilab nusxalash mumkin.
            child: SelectableText(msg, style: const TextStyle(fontSize: 13)),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: msg));
              messenger.showSnackBar(
                const SnackBar(content: Text('Xato matni nusxalandi')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Nusxalash'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Yopish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Qayta urinish'),
          ),
        ],
      ),
    );
    if (retry == true) await onRetry(project);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget trailing;
    String subtitle;

    switch (project.status) {
      case ProjectStatus.separating:
        final elapsed = project.startedAt != null
            ? '  •  ${formatDuration(DateTime.now().difference(project.startedAt!))}'
            : '';
        subtitle = 'Ajratilmoqda ${(project.progress * 100).round()}%$elapsed';
        trailing = SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            value: project.progress > 0 ? project.progress : null,
            strokeWidth: 3,
          ),
        );
        break;
      case ProjectStatus.ready:
        final dur = formatDuration(Duration(seconds: project.durationSec.round()));
        subtitle = '$dur  •  ${project.stems.length} qism  •  '
            '${formatRenderTime(project.renderSeconds)}';
        trailing = const Icon(Icons.play_circle_fill, size: 32);
        break;
      case ProjectStatus.error:
        subtitle = 'Xato yuz berdi';
        trailing = const Icon(Icons.error_outline, color: Colors.redAccent);
        break;
      case ProjectStatus.importing:
        subtitle = 'Yuklanmoqda...';
        trailing = const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 3),
        );
        break;
      case ProjectStatus.queued:
        subtitle = 'Navbatda...';
        trailing = const SizedBox(
          width: 28,
          height: 28,
          child: Icon(Icons.schedule, size: 22, color: Colors.grey),
        );
        break;
    }

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: const Icon(Icons.audiotrack),
        ),
        title: Text(project.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Row(
          children: [
            _EngineBadge(engine: project.engine),
            const SizedBox(width: 8),
            Expanded(
              child: Text(subtitle,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        trailing: trailing,
        onTap: () {
          if (project.status == ProjectStatus.error) {
            _showError(context);
          } else {
            onTap(project);
          }
        },
        onLongPress: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text("O'chirish"),
              content: Text('"${project.name}" o\'chirilsinmi?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Bekor')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text("O'chirish")),
              ],
            ),
          );
          if (ok == true) await onDelete(project);
        },
      ),
    );
  }
}
