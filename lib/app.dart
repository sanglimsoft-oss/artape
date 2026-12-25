import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/home/home_page.dart';

const _accent = Color(0xFF8A6A00);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(colorSchemeSeed: _accent),
      darkTheme: ThemeData(
        colorSchemeSeed: _accent,
        brightness: Brightness.dark,
      ),
      home: const HomePage(),
    );
  }
}
