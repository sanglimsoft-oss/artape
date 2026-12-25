import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/app_info.dart';
import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final korean = Localizations.localeOf(context).languageCode == 'ko';
    String t(String en, String ko) => korean ? ko : en;
    final name = t(AppInfo.nameEn, AppInfo.nameKo);
    return Scaffold(
      appBar: AppBar(title: Text(t('Settings', '설정'))),
      body: ListView(
        children: [
          Consumer(
            builder: (context, ref, _) => ListTile(
              title: Text(t('Unit', '단위')),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<LengthUnit>(
                  showSelectedIcon: false,
                  segments: [
                    for (final unit in LengthUnit.values)
                      ButtonSegment(value: unit, label: Text(unitLabel(unit))),
                  ],
                  selected: {ref.watch(settingsProvider).unit},
                  onSelectionChanged: (s) =>
                      ref.read(settingsProvider.notifier).setUnit(s.single),
                ),
              ),
            ),
          ),
          ListTile(
            title: Text(t('About accuracy', '측정 오차 안내')),
            subtitle: Text(context.accuracyNotice),
          ),
          const Divider(),
          if (defaultTargetPlatform == TargetPlatform.android)
            ListTile(
              title: const Text('Google Play Services for AR'),
              subtitle: Text(context.arCoreNotice),
              onTap: () => openLink(
                context,
                Uri.parse('https://policies.google.com/privacy'),
              ),
            ),
          AboutTiles(
            appName: name,
            sourceUrl: AppInfo.sourceUrl,
            organizationUrl: AppInfo.organizationUrl,
            supportEmail: AppInfo.supportEmail,
          ),
        ],
      ),
    );
  }
}
