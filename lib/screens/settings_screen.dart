import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settings = SettingsService.instance;

  @override
  void initState() {
    super.initState();
    _settings.load();
  }

  Future<void> _pickDir() async {
    final dir = await FilePicker.getDirectoryPath(
      dialogTitle: 'Saqlash papkasini tanlang',
    );
    if (dir != null) {
      await _settings.setDefaultExportDir(dir);
    }
  }

  Future<void> _clear() async {
    await _settings.setDefaultExportDir(null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sozlamalar')),
      body: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) {
          final dir = _settings.defaultExportDir;
          return ListView(
            padding: const EdgeInsets.all(8),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('SAQLASH',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1)),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: const Text('Standart saqlash papkasi'),
                  subtitle: Text(
                    dir ?? "Tanlanmagan — birinchi saqlashda so'raladi",
                    style: TextStyle(
                      color: dir == null ? Colors.orange.shade300 : null,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dir != null)
                        IconButton(
                          tooltip: 'Tozalash',
                          icon: const Icon(Icons.clear),
                          onPressed: _clear,
                        ),
                      IconButton(
                        tooltip: 'Tanlash',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _pickDir,
                      ),
                    ],
                  ),
                  onTap: _pickDir,
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  "Mikslar (vokal/musiqa foizlari bilan) shu papkaga saqlanadi. "
                  "Papka tanlanmagan bo'lsa, birinchi marta saqlaganda so'raladi "
                  "va keyin shu yer eslab qolinadi.",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
