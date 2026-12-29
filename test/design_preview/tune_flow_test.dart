import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqlink_app/design_preview/toss.dart';

void main() {
  Future<void> start(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: cleanDesign.theme, home: const TuneFlow()));
    await tester.tap(find.text('시작하기'));
    await tester.pump();
  }

  Future<void> answerAll(WidgetTester tester, String label) async {
    while (find.text('소리가 들리나요?').evaluate().isNotEmpty) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
  }

  testWidgets('소리가 없을 때도 들린다고 하면 다시 하자고 한다', (tester) async {
    await start(tester);
    await answerAll(tester, '들려요');
    expect(find.text('한 번 더\n해볼까요?'), findsOneWidget);
    await tester.tap(find.text('기본 소리로 정하기'));
    await tester.pump();
    expect(find.text('소리 크기를\n정해주세요'), findsOneWidget);
  });

  testWidgets('작은 폰에서 글씨를 키워도 넘치지 않는다', (tester) async {
    await start(tester, size: const Size(360, 640), textScale: 1.5);
    await answerAll(tester, '들려요');
    await tester.tap(find.text('기본 소리로 정하기'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('하나도 못 들으면 알려주고 다시 검사할 수 있다', (tester) async {
    await start(tester);
    await answerAll(tester, '안 들려요');
    expect(find.text('들리는 소리를\n찾지 못했어요'), findsOneWidget);
    await tester.tap(find.text('다시 검사하기'));
    await tester.pump();
    expect(find.text('소리가 들리나요?'), findsOneWidget);
  });
}
