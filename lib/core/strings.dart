import 'package:flutter/widgets.dart';

/// Picks the Korean or English text for the current locale.
extension Strings on BuildContext {
  bool get isKorean => Localizations.localeOf(this).languageCode == 'ko';

  String tr(String en, String ko) => isKorean ? ko : en;

  /// Google asks apps that use ARCore to show this.
  String get arCoreNotice => tr(
    'This application runs on Google Play Services for AR (ARCore), which is '
        'provided by Google and governed by the Google Privacy Policy.',
    '이 앱은 Google이 제공하는 AR용 Google Play 서비스(ARCore)를 사용하며, '
        'Google 개인정보처리방침이 적용됩니다.',
  );

  String get accuracyNotice => tr(
    'For reference only. Measure with a real tool before building or cutting.',
    '참고용 측정이며 시공·재단 전 실측이 필요합니다.',
  );
}
