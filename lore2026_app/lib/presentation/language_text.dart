import 'package:flutter/widgets.dart';

import '../application/language_settings.dart';
import '../hd_config.dart';

String displayText(String text) => HDLanguageSettings().displayText(text);

/// Plain game text. Keep the canonical name or message in the model and
/// convert it only when constructing the visible widget.
class HDText extends StatelessWidget {
  const HDText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.semanticsLabel,
    this.original = false,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final String? semanticsLabel;
  final bool original;

  @override
  Widget build(BuildContext context) {
    final scriptMode = HDLanguageSettings().selected.isScriptMode && !original;
    final text = Text(
      original ? data : displayText(data),
      style: scriptMode
          ? (style ?? const TextStyle()).copyWith(
              fontFamilyFallback: [
                ...HDConfig.scriptFonts,
                ...?style?.fontFamilyFallback,
              ],
            )
          : style,
      textAlign: textAlign,
      maxLines: maxLines,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      semanticsLabel: semanticsLabel,
    );
    // 좁은 HUD 칸의 글자는 문자마다 폭이 달라진다. 한 줄 표시 영역에서
    // 전체 글자를 읽을 수 있게 필요한 경우에만 축소한다.
    if (scriptMode && (maxLines == 1 || softWrap == false)) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: switch (textAlign) {
          TextAlign.right || TextAlign.end => Alignment.centerRight,
          TextAlign.center => Alignment.center,
          _ => Alignment.centerLeft,
        },
        child: text,
      );
    }
    return text;
  }
}
