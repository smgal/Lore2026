import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/scripting/draconian_text.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/troll_text.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('16px에서 종족 문자와 한글의 폭·기준선이 맞고 트롤어는 줄마다 왼쪽 정렬 RTL이다', () async {
    for (final family in ['DungGeunMo', ...HDConfig.scriptFonts]) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/$family.ttf'));
      await loader.load();
    }
    const style = TextStyle(
      fontFamily: 'DungGeunMo',
      fontFamilyFallback: HDConfig.scriptFonts,
      fontSize: HDConfig.consoleFontSize,
      height: HDConfig.consoleLineHeight,
    );
    final painter = TextPainter(textDirection: TextDirection.ltr);
    addTearDown(painter.dispose);
    (double, double) measure(String text) {
      painter.text = TextSpan(text: text, style: style);
      painter.layout();
      final line = painter.computeLineMetrics().single;
      return (line.width, line.baseline);
    }

    // Font metrics can differ by tiny floating-point amounts across platforms.
    const metricTolerance = 0.001;
    Matcher metric(double expected) => closeTo(expected, metricTolerance);

    final (width, baseline) = measure('한');
    expect(width, metric(16));
    void expectMetrics(String text, double expectedWidth) {
      final (actualWidth, actualBaseline) = measure(text);
      expect(actualWidth, metric(expectedWidth), reason: text);
      expect(actualBaseline, metric(baseline), reason: text);
    }

    expect(encodeDraconian('ㄱㅏㄱㅏㅁ'), encodeDraconian('가감'));
    expect(encodeDraconian('닭'), encodeDraconian('닭'));
    expect(encodeDraconian('@1Lore 09@@!'), '@1Lore \ue760\ue769@@\ue770');
    expect(encodeDraconian('!?.,'), '\ue770\ue771\ue772\ue773');
    expectMetrics(encodeDraconian('코니의 저버르!?'), 120.0);
    expectMetrics('한${encodeDraconian("가감값")}글', 128.0);
    expectMetrics(encodeDraconian('0123456789'), 80.0);
    for (var v = 0; v < 21; v++) {
      final syllable = String.fromCharCode(0xac00 + v * 28);
      expectMetrics(encodeDraconian(syllable), 16.0);
    }
    painter.text = TextSpan(text: encodeDraconian('가나다라'), style: style);
    painter.layout(maxWidth: 32);
    expect(painter.computeLineMetrics().map((line) => line.width), [
      metric(32),
      metric(32),
    ]);
    expectMetrics(encodeTroll('가'), 16.0);
    expectMetrics(encodeTroll('갈 닭 값'), 112.0);
    final longWord = HDTextUtils.splitToRawLines(
      encodeTroll('가' * 9),
      48,
      style,
    );
    expect(longWord, hasLength(3));
    for (final line in longWord) {
      expectMetrics(line, 48.0);
      expect(line, contains('\u202e'));
    }
    expectMetrics('한${encodeTroll("가감값힣")}글', 144.0);
    expectMetrics(encodeTroll('0123456789'), 80.0);
    final wrapped = HDTextUtils.splitToLines(
      encodeTroll('가 감 나 123'),
      56,
      style,
    );
    expect(wrapped, hasLength(2));
    for (final span in wrapped) {
      painter.text = span;
      painter.layout(maxWidth: 120);
      final line = painter.computeLineMetrics().single;
      expect(line.left, metric(0));
      expect(line.baseline, metric(baseline));
      final text = span.toPlainText();
      double left(int code, int count) {
        final i = text.indexOf(String.fromCharCode(code));
        return painter
            .getBoxesForSelection(
              TextSelection(baseOffset: i, extentOffset: i + count),
            )
            .single
            .left;
      }

      if (span == wrapped.first) {
        expect(line.width, metric(56));
        expect(left(0xe64f, 1), metric(0));
        expect(left(0xe600, 2), metric(40));
      } else {
        expect(line.width, metric(48));
        expect(left(0xe602, 2), metric(32));
        expect(left(0xe661, 1), metric(0));
        expect(left(0xe663, 1), metric(16));
      }
    }
    final dialog = [
      for (final scene in ['TrolTown', 'Vesper', 'Ground3'])
        await rootBundle.loadString('assets/ep3/$scene.cm2'),
      for (final id in ['troll_king', 'troll_physicist'])
        await rootBundle.loadString('assets/ep3/npcs/$id/dialog.cm2'),
    ].join('\n');
    final samples = RegExp(r'\{tro:[말글]:([^}]+)\}').allMatches(dialog);
    expect(samples, hasLength(16));
    const maxWidth = HDConfig.consoleWidth - 48;
    for (final sample in samples) {
      final lines = HDTextUtils.splitToRawLines(
        '@B트롤 주민@@: ${encodeTroll(sample[1]!)}',
        maxWidth,
        style,
      );
      for (final line in lines) {
        painter.text = HDTextUtils.parseRichText(line, baseStyle: style);
        painter.layout();
        expect(painter.width, lessThanOrEqualTo(maxWidth + metricTolerance));
        expect(painter.computeLineMetrics().single.baseline, metric(baseline));
      }
    }
    expect(encodeKobold('ㄱㅏㄱㅏㅁ'), encodeKobold('가감'));
    expect(encodeKobold('감'), encodeKobold('감'));
    expect(encodeKobold('@1Lore 09@@!'), '@1Lore \ue560\ue569@@!');
    expectMetrics('한${encodeKobold("가감값힣")}글', 96.0);
    expectMetrics(encodeKobold('0123456789'), 80.0);
    painter.text = TextSpan(text: encodeKobold('가감값힣'), style: style);
    painter.layout(maxWidth: 32);
    expect(painter.computeLineMetrics().map((line) => line.width), [
      metric(32),
      metric(32),
    ]);
    for (final rune in encodeOrc(
      'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎㅏㅑㅓㅕㅣㅐㅒㅔㅖㅗㅛㅜㅠㅡ0123456789',
    ).runes) {
      expectMetrics(String.fromCharCode(rune), 8.0);
    }
    expectMetrics('한${encodeOrc("감네장")}글', 96.0);
  });
}
