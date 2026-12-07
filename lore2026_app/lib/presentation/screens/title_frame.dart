import 'package:flutter/widgets.dart';

class TitleFramePainter extends CustomPainter {
  const TitleFramePainter(this.fill, this.bold);
  final Color fill;
  final bool bold;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final box = bold ? size : Size(size.width - 1, size.height - 1);
    void edge(double inset, Color top, Color bottom) {
      final w = box.width - 2 * inset, h = box.height - 2 * inset;
      paint.color = top;
      canvas.drawRect(Rect.fromLTWH(inset, inset, w, 1), paint);
      canvas.drawRect(Rect.fromLTWH(inset, inset, 1, h), paint);
      paint.color = bottom;
      canvas.drawRect(Rect.fromLTWH(inset, inset + h - 1, w, 1), paint);
      canvas.drawRect(Rect.fromLTWH(inset + w - 1, inset, 1, h), paint);
    }

    if (!bold) {
      canvas.drawRect(
        const Offset(1, 1) & box,
        paint..color = const Color(0xff000000),
      );
    }
    canvas.drawRect(Offset.zero & box, paint..color = fill);
    edge(0, const Color(0xffffffff), const Color(0xff555555));
    if (bold) {
      edge(1, const Color(0xffffffff), const Color(0xff555555));
      edge(3, const Color(0xff555555), const Color(0xffffffff));
      edge(4, const Color(0xff555555), const Color(0xffffffff));
    } else {
      edge(1, const Color(0xff555555), const Color(0xff555555));
      edge(2, const Color(0xffffffff), const Color(0xff555555));
    }
  }

  @override
  bool shouldRepaint(TitleFramePainter old) =>
      old.fill != fill || old.bold != bold;
}
