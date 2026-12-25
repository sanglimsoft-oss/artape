import 'package:flutter/widgets.dart';

/// Picks the Korean or English text for the current locale.
extension Strings on BuildContext {
  bool get isKorean => Localizations.localeOf(this).languageCode == 'ko';

  String tr(String en, String ko) => isKorean ? ko : en;

  String get accuracyNotice => tr(
    'For reference only. Measure with a real tool before building or cutting.',
    '참고용 측정이며 시공·재단 전 실측이 필요합니다.',
  );
}
