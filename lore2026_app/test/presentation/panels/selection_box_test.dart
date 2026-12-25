import 'package:flutter/rendering.dart';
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

  Future<void> showMenu(WidgetTester tester, HDSelectionWindow window) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Stack(children: [HDWindowWidget(window: window)]),
        ),
      ),
    );
  }

  testWidgets('팝업의 초능력 비용만 작고 어두운 글씨로 표시한다', (tester) async {
    const labels = [
      (name: '상자 밀기', cost: '(HP-5·MP-5)', detail: ''),
      (name: '초감각', cost: '(HP-5)', detail: ' · 20걸음'),
      (name: '예언', cost: '(HP0)', detail: ''),
    ];
    await showMenu(
      tester,
      HDSelectionWindow(
        choices: [for (final row in labels) '${row.name} ${row.cost}${row.detail}'],
      ),
    );

    for (final row in labels) {
      final label = '${row.name} ${row.cost}${row.detail}';
      final text = tester.widget<RichText>(
        find.byWidgetPredicate(
          (widget) => widget is RichText && widget.text.toPlainText() == label,
        ),
      );
      final styles = <String, TextStyle?>{};
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          styles[span.text!] = span.style;
        }
        return true;
      });
      expect(styles['${row.name} ']?.fontSize, 16);
      expect(styles[row.cost]?.fontSize, 13);
      expect(styles[row.cost]?.color, const Color(0xFFBDBDBD));
      if (row.detail.isNotEmpty) {
        expect(styles[row.detail]?.fontSize, 16);
      }
    }
  });

  double rightEdge(WidgetTester tester, String amount) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.text(amount, findRichText: true),
    );
    final box = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: amount.length),
    ).single;
    return paragraph.localToGlobal(Offset(box.right, 0)).dx;
  }

  double column(WidgetTester tester, String text) {
    final cells = find.text(text, findRichText: true);
    expect(cells, findsNWidgets(6));
    return List.generate(6, (i) => tester.getTopLeft(cells.at(i)).dx)
        .toSet()
        .single;
  }

  testWidgets('상점의 금, 금액 끝자리, 단위는 선택과 스크롤에 관계없이 정렬된다', (tester) async {
    final window = HDSelectionWindow(choices: [
      '무기 상점',
      '단도\t금\t100\t개',
      '기병창\t금\t1000\t개',
      '단창\t금\t1500\t개',
      '레이피어\t금\t4000\t개',
      '삼지창\t금\t8000\t개',
      '랜서\t금\t35000\t개',
      '아주 긴 무기 이름\t금\t120000\t개',
    ]);
    await showMenu(tester, window);

    final gold = column(tester, '금');
    final unit = column(tester, '개');
    final amount = rightEdge(tester, '100');
    expect(rightEdge(tester, '35000'), amount);
    for (var i = 0; i < 6; i++) {
      window.moveCursor(1);
    }
    await tester.pump();
    expect(column(tester, '금'), gold);
    expect(column(tester, '개'), unit);
    expect(rightEdge(tester, '120000'), amount);
  });

  testWidgets('경험치 훈련의 금액과 시간은 각각 오른쪽 정렬된다', (tester) async {
    final window = HDSelectionWindow(
      choices: [
        '경험치 훈련',
        for (var n = 1; n <= 10; n++)
          '금\t${n * 10000}\t개; 소요 시간 :\t$n\t시간',
      ],
      selectedIndex: 10,
    );
    await showMenu(tester, window);
    expect(rightEdge(tester, '50000'), rightEdge(tester, '100000'));
    expect(rightEdge(tester, '5'), rightEdge(tester, '10'));
    expect(column(tester, '시간'), greaterThan(column(tester, '개; 소요 시간 :')));
  });
}
