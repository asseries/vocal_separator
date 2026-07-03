import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/app_controller.dart';
import 'services/settings_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SettingsService.instance.load();
  runApp(const VocalSeparatorApp());
}

class VocalSeparatorApp extends StatefulWidget {
  const VocalSeparatorApp({super.key});

  @override
  State<VocalSeparatorApp> createState() => _VocalSeparatorAppState();
}

class _VocalSeparatorAppState extends State<VocalSeparatorApp> {
  final AppController _controller = AppController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7C5CFF),
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'Vocal Separator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0E0E14),
      ),
      home: HomeScreen(controller: _controller),
    );
  }
}
