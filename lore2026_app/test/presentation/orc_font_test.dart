import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';
import 'package:lore2026_app/hd_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('16px에서 코볼트 한 음절과 오크 두 글자는 한글 한 글자 폭이고 혼용해도 기준선이 같다', () async {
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

    final (width, baseline) = measure('한');
    expect(width, 16);
    expect(encodeKobold('ㄱㅏㄱㅏㅁ'), encodeKobold('가감'));
    expect(encodeKobold('감'), encodeKobold('감'));
    expect(encodeKobold('@1Lore 09@@!'), '@1Lore \ue560\ue569@@!');
    expect(measure('한${encodeKobold("가감값힣")}글'), (96.0, baseline));
    expect(measure(encodeKobold('0123456789')), (80.0, baseline));
    painter.text = TextSpan(text: encodeKobold('가감값힣'), style: style);
    painter.layout(maxWidth: 32);
    expect(painter.computeLineMetrics().map((line) => line.width), [32, 32]);
    for (final rune in encodeOrc(
      'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎㅏㅑㅓㅕㅣㅐㅒㅔㅖㅗㅛㅜㅠㅡ0123456789',
    ).runes) {
      expect(measure(String.fromCharCode(rune)), (8.0, baseline));
    }
    expect(measure('한${encodeOrc("감네장")}글'), (96.0, baseline));
  });
}
