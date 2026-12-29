import 'package:flutter/material.dart';

import 'design_preview/common.dart';
import 'design_preview/toss.dart';

final designs = <DesignSet>[cleanDesign, tuneDesign];

void main() => runApp(const DesignPreviewApp());

/// 시안 고르기용 임시 첫 화면. 좌우로 밀면 다음 화면이 나온다.
class DesignPreviewApp extends StatelessWidget {
  const DesignPreviewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ResQLink',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Pretendard'),
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('디자인 시안')),
        body: ListView(
          children: [
            for (final d in designs)
              ListTile(
                title: Text(d.name),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => Theme(data: d.theme, child: PageView(children: d.screens))),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
