import 'package:flutter/material.dart';

import '../../core/strings.dart';
import 'converter_view.dart';
import 'level_view.dart';
import 'ruler_view.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Tools', '도구')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('Ruler', '화면 자')),
              Tab(text: context.tr('Level', '수평계')),
              Tab(text: context.tr('Convert', '단위 변환')),
            ],
          ),
        ),
        // Swiping would fight with dragging the ruler marker.
        body: const TabBarView(
          physics: NeverScrollableScrollPhysics(),
          children: [RulerView(), LevelView(), ConverterView()],
        ),
      ),
    );
  }
}
