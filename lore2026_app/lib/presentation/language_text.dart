import 'package:flutter/widgets.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;

import '../application/language_settings.dart';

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
    final settings = HDLanguageSettings();
    if (original) return _buildText(settings);
    // A const HDText may be reused when its parent rebuilds. Subscribe at
    // the text itself so already-mounted labels also follow language changes.
    return ListenableBuilder(
      listenable: settings,
      builder: (context, child) => _buildText(settings),
    );
  }

  Widget _buildText(HDLanguageSettings settings) {
    final localized = settings.selected.usesLocalizedLayout && !original;
    final value = original ? data : displayText(data);
    final spans = localized
        ? settings.localizedSpans(value, style ?? const TextStyle())
        : [TextSpan(text: value, style: style)];
    final label = original || semanticsLabel == null
        ? semanticsLabel
        : LoreMessages.revealNames(settings.sourceText(semanticsLabel!));
    final text = spans.length == 1
        ? Text(
            value,
            style: spans.single.style,
            textAlign: textAlign,
            maxLines: maxLines,
            softWrap: softWrap,
            overflow: overflow,
            textScaler: textScaler,
            semanticsLabel: label,
          )
        : Text.rich(
            TextSpan(children: spans),
            textAlign: textAlign,
            maxLines: maxLines,
            softWrap: softWrap,
            overflow: overflow,
            textScaler: textScaler,
            semanticsLabel: label,
          );
    // 좁은 HUD 칸의 글자는 문자마다 폭이 달라진다. 한 줄 표시 영역에서
    // 전체 글자를 읽을 수 있게 필요한 경우에만 축소한다.
    if (localized && (maxLines == 1 || softWrap == false)) {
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
