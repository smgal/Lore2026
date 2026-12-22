import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:flutter/material.dart';
import '../language_text.dart';

import '../../application/game_session.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import 'moon_phase_icon.dart';

/// 맵 바로 위 32px 정보 바 — 날짜 · 달 위상(달빛 활성 시) · 시각을 16px로 표시.
///
/// 맵 타일 위에 글자를 겹치지 않고 9×9 정사각 맵(288×288) 위에 고정한다.
class HDMapHeaderBar extends StatelessWidget {
  const HDMapHeaderBar({super.key});

  static const Color _bg = Color(0xFF0B101D);
  static const Color _border = Color(0xFF253456);
  static const Color _dateColor = Color(0xFFDCE6F5);
  static const Color _clockColor = Color(0xFFF0F6FF);

  @override
  Widget build(BuildContext context) {
    final game = HDGameMain();
    final session = HDGameSession();

    return Container(
      width: HDConfig.mapViewportWidth,
      height: HDConfig.mapHeaderHeight,
      decoration: const BoxDecoration(
        color: _bg,
        border: Border(
          bottom: BorderSide(color: _border, width: 1),
          right: BorderSide(color: _border, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListenableBuilder(
        listenable: Listenable.merge([game, game.party]),
        builder: (context, _) {
          final world = game.party.world;
          final clock = world.calendar;
          final showMoon = isMoonlightActive(
            world: world,
            mapType: session.gameOption.mapType,
            darkZone: session.mapRuntime.darkZone,
            mapAllowsMoonlight: session.mapInfo?.allowsMoonlight,
          );
          final h = clock.hour.toString().padLeft(2, '0');
          final m = clock.minute.toString().padLeft(2, '0');
          final s = clock.second.toString().padLeft(2, '0');

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: HDText(
                      LoreMessages.text(
                        "lore2026_app.lib.presentation.panels.map_header_bar.message.2d1bd32f65ae2473",
                        "{arg0}년 {arg1}월 {arg2}일",
                        {
                          'arg0': clock.year,
                          'arg1': clock.month,
                          'arg2': clock.day,
                        },
                      ),
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontFamily: 'DungGeunMo',
                        color: _dateColor,
                        fontSize: HDConfig.consoleFontSize,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showMoon) ...[
                    MoonPhaseIcon(day: clock.day, size: 18, glowing: true),
                    const SizedBox(width: 5),
                  ],
                  HDText(
                    '$h:$m:$s',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontFamily: 'DungGeunMo',
                      color: _clockColor,
                      fontSize: HDConfig.consoleFontSize,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
