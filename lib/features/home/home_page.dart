import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../measure/measure_page.dart';
import '../records/records_page.dart';
import '../settings/settings_page.dart';
import '../tools/tools_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Only the visible page exists, so the camera and sensors stop with it.
      body: switch (_index) {
        0 => MeasurePage(onOpenTools: () => setState(() => _index = 2)),
        1 => const RecordsPage(),
        2 => const ToolsPage(),
        _ => const SettingsPage(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.center_focus_strong_outlined),
            label: context.tr('Measure', '측정'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.list_alt_outlined),
            label: context.tr('Records', '기록'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.straighten),
            label: context.tr('Tools', '도구'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: context.tr('Settings', '설정'),
          ),
        ],
      ),
    );
  }
}
