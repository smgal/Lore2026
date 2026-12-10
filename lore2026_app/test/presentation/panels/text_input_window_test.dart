import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/domain/window/text_input_window_data.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';

void main() {
  testWidgets('이름 입력 창은 IME 조합 중인 글자에 밑줄을 긋지 않는다', (tester) async {
    final window = HDTextInputWindow(prompt: '이름을 입력하십시오');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(children: [HDWindowWidget(window: window)]),
        ),
      ),
    );
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    final controller = field.controller!;
    controller.value = const TextEditingValue(
      text: '홍홍',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 1, end: 2),
    );
    await tester.pump();

    final context = tester.element(find.byType(TextField));
    final span = controller.buildTextSpan(
      context: context,
      style: field.style,
      withComposing: true,
    );

    expect(span.toPlainText(), '홍홍');
    span.visitChildren((child) {
      if (child is TextSpan) {
        expect(child.style?.decoration, isNot(TextDecoration.underline));
      }
      return true;
    });
  });
}
