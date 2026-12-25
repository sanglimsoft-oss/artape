import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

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
              onTap: () => _open(
                context,
                Uri.parse('https://policies.google.com/privacy'),
              ),
            ),
          ListTile(
            title: Text(t('Source code', '소스 코드')),
            subtitle: const Text(AppInfo.sourceUrl),
            onTap: () => _open(context, Uri.parse(AppInfo.sourceUrl)),
          ),
          ListTile(
            title: Text(t('More open-source apps', '다른 오픈소스 앱')),
            subtitle: const Text(AppInfo.organizationUrl),
            onTap: () => _open(context, Uri.parse(AppInfo.organizationUrl)),
          ),
          ListTile(
            title: Text(t('Contact', '문의')),
            subtitle: const Text(AppInfo.supportEmail),
            onTap: () => _open(
              context,
              Uri(
                scheme: 'mailto',
                path: AppInfo.supportEmail,
                query: 'subject=${Uri.encodeComponent(name)}',
              ),
            ),
          ),
          ListTile(
            title: Text(t('Open-source licenses', '오픈소스 라이선스')),
            onTap: () =>
                showLicensePage(context: context, applicationName: name),
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(uri.scheme == 'mailto' ? uri.path : '$uri')),
      );
    }
  }
}
