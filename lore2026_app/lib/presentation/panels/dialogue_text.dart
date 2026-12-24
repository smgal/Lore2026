import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../domain/console/console_log.dart';
import '../../utils/hd_text_utils.dart';

Color _nameColor(HDDialogueNameKind kind) => switch (kind) {
  HDDialogueNameKind.person => const Color(0xFFC5AE9C),
  HDDialogueNameKind.place => const Color(0xFFA8B8CD),
};

class HDDialogueText extends StatelessWidget {
  const HDDialogueText(this.line, {super.key, required this.style});

  final HDConsoleLine line;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final parsed = HDTextUtils.parseRichText(
      line.raw,
      baseStyle: style,
      converted: true,
    );
    if (line.names.isEmpty) return Text.rich(parsed);

    final runs = <TextSpan>[];
    var offset = 0;
    for (final child in parsed.children!.cast<TextSpan>()) {
      final value = child.text!;
      final end = offset + value.length;
      var cursor = offset;
      for (final name in line.names) {
        final from = name.start.clamp(offset, end);
        final to = name.end.clamp(offset, end);
        if (from == to) continue;
        if (cursor < from) {
          runs.add(
            TextSpan(
              text: value.substring(cursor - offset, from - offset),
              style: child.style,
            ),
          );
        }
        runs.add(
          TextSpan(
            text: value.substring(from - offset, to - offset),
            style: child.style!.copyWith(color: _nameColor(name.kind)),
          ),
        );
        cursor = to;
      }
      if (cursor < end) {
        runs.add(
          TextSpan(text: value.substring(cursor - offset), style: child.style),
        );
      }
      offset = end;
    }
    return _NameUnderlines(
      names: line.names,
      baseColor: style.color!,
      child: Text.rich(TextSpan(children: runs)),
    );
  }
}

class _NameUnderlines extends SingleChildRenderObjectWidget {
  const _NameUnderlines({
    required this.names,
    required this.baseColor,
    required super.child,
  });

  final List<HDDialogueNameRange> names;
  final Color baseColor;

  @override
  _RenderNameUnderlines createRenderObject(BuildContext context) =>
      _RenderNameUnderlines(names, baseColor);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNameUnderlines renderObject,
  ) {
    renderObject
      ..names = names
      ..baseColor = baseColor
      ..markNeedsPaint();
  }
}

class _RenderNameUnderlines extends RenderProxyBox {
  _RenderNameUnderlines(this.names, this.baseColor);

  List<HDDialogueNameRange> names;
  Color baseColor;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final paragraph = child;
    if (paragraph is! RenderParagraph) return;

    final scale = paragraph.textScaler.scale(16) / 16;
    final dash = 2.6 * scale;
    final gap = 1.7 * scale;
    final thickness = 0.9 * scale;
    final brush = Paint();
    for (final name in names) {
      brush.color = Color.lerp(baseColor, _nameColor(name.kind), 0.78)!;
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: name.start, extentOffset: name.end),
        boxHeightStyle: BoxHeightStyle.includeLineSpacingMiddle,
      );
      for (final box in boxes) {
        final y = (box.bottom - thickness).clamp(0.0, size.height - thickness);
        for (
          var x = box.left + 0.5 * scale;
          x + dash <= box.right;
          x += dash + gap
        ) {
          context.canvas.drawRect(
            Rect.fromLTWH(offset.dx + x, offset.dy + y, dash, thickness),
            brush,
          );
        }
      }
    }
  }
}
