import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lore_world/lore_world.dart';

import '../../domain/lighting/sight_calculator.dart';

/// 날짜(1~30일)에 따른 한국어 달 위상 이름.
///
/// [HDSightCalculator.lunarIllumination] 기준(1일 그믐달 → 8일 상현달 →
/// 15일 보름달 → 23일 하현달 → 30일 그믐달)과 일치한다.
String moonPhaseLabel(int day) {
  final d = day.clamp(1, LoreCalendar.daysPerMonth);
  if (d <= 1 || d >= 26) return '그믐달';
  if (d <= 6) return '초승달';
  if (d <= 9) return '상현달';
  if (d <= 13) return '차는 달';
  if (d <= 16) return '보름달';
  if (d <= 20) return '기우는 달';
  return '하현달';
}

/// 지금 이 맵의 밤하늘에 달빛이 실제로 비치고 있는가.
///
/// 낮(`isDaytime`)이거나 실내·동굴·암흑 구역이거나 그믐달(`illumination == 0`)이면
/// `false`를 돌려준다.
bool isMoonlightActive({
  required LoreWorld world,
  required int mapType,
  bool darkZone = false,
  bool? mapAllowsMoonlight,
}) {
  if (world.calendar.isDaytime) return false;
  return HDSightCalculator.isInMoonlight(
    world: world,
    mapType: mapType,
    darkZone: darkZone,
    mapAllowsMoonlight: mapAllowsMoonlight,
  );
}

/// 날짜(1~30일)에 따라 초승 → 상현 → 보름 → 하현 → 그믐 모양을 그리는 달 아이콘.
///
/// 북반구 기준으로 상현(1~15일)은 오른쪽이, 하현(16~30일)은 왼쪽이 밝다.
class MoonPhaseIcon extends StatelessWidget {
  const MoonPhaseIcon({
    super.key,
    required this.day,
    this.size = 24,
    this.glowing = false,
    this.dimmed = false,
  });

  final int day;
  final double size;
  final bool glowing;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MoonPhasePainter(
          day: day.clamp(1, LoreCalendar.daysPerMonth),
          glowing: glowing,
          dimmed: dimmed,
        ),
      ),
    );
  }
}

class _MoonPhasePainter extends CustomPainter {
  const _MoonPhasePainter({
    required this.day,
    required this.glowing,
    required this.dimmed,
  });

  final int day;
  final bool glowing;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.44;
    final illum = HDSightCalculator.lunarIllumination(day);
    final waxing = day <= 15;

    final darkColor = dimmed
        ? const Color(0xFF141B2B)
        : const Color(0xFF192238);
    final litColor = dimmed
        ? const Color(0xFFB7B08A)
        : (glowing ? const Color(0xFFFFF4B8) : const Color(0xFFF2E29B));

    // 밤하늘 달빛이 활성일 때 은은한 후광.
    if (glowing && illum > 0) {
      final glowPaint = Paint()
        ..color = const Color(0xFFFFE57F).withValues(alpha: 0.25 + 0.25 * illum)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.45);
      canvas.drawCircle(center, r * 1.05, glowPaint);
    }

    final circleRect = Rect.fromCircle(center: center, radius: r);
    final clipPath = Path()..addOval(circleRect);

    canvas.save();
    canvas.clipPath(clipPath);

    // 1. 어두운 달 바탕.
    canvas.drawCircle(center, r, Paint()..color = darkColor);

    // 2. 밝은 반원 + 명암 경계(타원) 투영.
    if (illum > 0.001) {
      final litPaint = Paint()..color = litColor;
      final darkPaint = Paint()..color = darkColor;

      // 상현(waxing): 오른쪽 반원, 하현(!waxing): 왼쪽 반원.
      final startAngle = waxing ? -math.pi / 2 : math.pi / 2;
      canvas.drawArc(circleRect, startAngle, math.pi, true, litPaint);

      final rx = r * (1.0 - 2.0 * illum).abs();
      if (rx > 0.2) {
        final terminatorRect = Rect.fromCenter(
          center: center,
          width: rx * 2,
          height: r * 2,
        );
        canvas.drawOval(
          terminatorRect,
          illum >= 0.5 ? litPaint : darkPaint,
        );
      }

      // 3. 달 표면 음영(크레이터 느낌) — 아주 은은하게.
      final craterPaint = Paint()
        ..color = const Color(0xFF8C7A42).withValues(alpha: dimmed ? 0.14 : 0.2);
      canvas.drawCircle(
        center + Offset(-r * 0.22, -r * 0.18),
        r * 0.19,
        craterPaint,
      );
      canvas.drawCircle(
        center + Offset(r * 0.25, r * 0.14),
        r * 0.15,
        craterPaint,
      );
      canvas.drawCircle(
        center + Offset(r * 0.05, -r * 0.34),
        r * 0.1,
        craterPaint,
      );
    }

    canvas.restore();

    // 4. 외곽선 — 그믐달이나 어두운 배경에서도 달의 윤곽이 또렷하게.
    final rimColor = glowing && illum > 0
        ? const Color(0xFFFFE57F).withValues(alpha: 0.65)
        : const Color(0xFF42547A).withValues(alpha: dimmed ? 0.55 : 0.8);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = rimColor,
    );
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter oldDelegate) =>
      oldDelegate.day != day ||
      oldDelegate.glowing != glowing ||
      oldDelegate.dimmed != dimmed;
}
