import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqlink_app/main.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    loader.addFont(File(p).readAsBytes().then(ByteData.sublistView));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _font('Pretendard', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Pretendard-$w.otf']);
    final root = Platform.environment['FLUTTER_ROOT']!;
    await _font('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
  });

  for (final (i, d) in designs.indexed) {
    testWidgets(d.name, (tester) async {
      debugDisableShadows = false;
      tester.view.physicalSize = const Size(1700 * 1.25, 900 * 1.25);
      tester.view.devicePixelRatio = 1.25;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: d.theme,
          home: ColoredBox(
            color: const Color(0xFFC9CDD3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final s in d.screens)
                  SizedBox(
                    width: 390,
                    height: 844,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: MediaQuery(
                        data: const MediaQueryData(size: Size(390, 844), padding: EdgeInsets.only(top: 34, bottom: 14)),
                        child: s,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('sheets/design_${i + 1}.png'));
      debugDisableShadows = true;
    });
  }
}
