import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world_text/lore_world_text.dart' as wt;
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';

/// 선택 창은 가장 긴 줄에 맞춰 넓어지고, 화면(800) 안에 머문다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('짧은 줄만 있으면 정해 둔 자리와 너비 그대로', () {
    final w = HDSelectionWindow(choices: ['당신의 성별은?', '남성', '여성'], x: 200, y: 100);
    expect(HDWindowWidget.selectionBox(w), (200.0, 400.0));
  });

  test('주인공 만들기 6번 질문 — 창이 넓어지고 왼쪽으로 옮겨 화면 안에 들어간다', () {
    final long = <String>[
      for (var v = 0; v < 2; v++) ...wt.questionChoices(5, v),
    ].reduce((a, b) => a.length >= b.length ? a : b);
    expect(long, contains('끝까지 열려 한다'));
    final w = HDSelectionWindow(choices: ['당신의 선택은?', long], x: 300, y: 250);
    final (left, width) = HDWindowWidget.selectionBox(w);
    expect(width, greaterThan(400));
    expect(left, greaterThanOrEqualTo(8));
    expect(left + width, lessThanOrEqualTo(792));
  });

  test('선택 창의 너비는 색상 표기를 뺀 글자에 맞춘다', () {
    final marked = List.filled(22, '@F가@@').join();
    final plain = List.filled(22, '가').join();
    final taggedWindow = HDSelectionWindow(choices: ['기술', marked]);
    final plainWindow = HDSelectionWindow(choices: ['기술', plain]);
    expect(
      HDWindowWidget.selectionBox(taggedWindow),
      HDWindowWidget.selectionBox(plainWindow),
    );
  });

  testWidgets('선택 창은 전투 기술의 색상만 적용하고 표기는 숨긴다', (tester) async {
    final window = HDSelectionWindow(
      choices: ['@E일행 모두를 치료@@', '@F모두 치료@@  @8MP 44×명@@', 'A@B'],
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Stack(children: [HDWindowWidget(window: window)]),
        ),
      ),
    );

    expect(find.text('일행 모두를 치료', findRichText: true), findsOneWidget);
    const label = '모두 치료  MP 44×명';
    final row = tester.widget<RichText>(find.byWidgetPredicate(
      (widget) => widget is RichText && widget.text.toPlainText() == label,
    ));
    final colors = <String, Color?>{};
    row.text.visitChildren((span) {
      if (span is TextSpan && span.text != null) {
        colors[span.text!] = span.style?.color;
      }
      return true;
    });
    expect(colors['모두 치료'], HDTextUtils.colorTable['F']);
    expect(colors['MP 44×명'], HDTextUtils.colorTable['8']);
    expect(find.text('A@B', findRichText: true), findsOneWidget);
  });
}
