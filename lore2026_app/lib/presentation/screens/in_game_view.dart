import 'package:flutter/material.dart';

import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../host/flutter_ui_host.dart';
import '../panels/console_panel.dart';
import '../panels/input_panel.dart';
import '../panels/map_header_bar.dart';
import '../panels/map_viewport.dart';
import '../panels/status_panel.dart';
import '../panels/window_view.dart';

/// 본 게임 화면 — 800×480 4분할(상단 바+9×9 지도 · 대화창 · 일행 정보/기록 ·
/// 확장 캐릭터 상태표)과 지도 위 오버레이(이름 목록 · 페이드 막).
class InGameView extends StatelessWidget {
  const InGameView({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            // Top row: header+9x9 map (left 288x320) + console (right 512x320).
            Row(
              children: [
                Column(
                  children: [
                    const HDMapHeaderBar(),
                    SizedBox(
                      width: HDConfig.mapViewportWidth,
                      height: HDConfig.mapAreaHeight,
                      child: ListenableBuilder(
                        listenable: HDGameMain(),
                        builder: (context, child) {
                          final map = HDGameMain().map;
                          if (map == null) {
                            return const ColoredBox(color: Colors.black);
                          }
                          return HDMapViewport(
                            key: ValueKey(map),
                            mapModel: map,
                            party: HDGameMain().party,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const HDDialogPanel(),
              ],
            ),
            // Bottom row: party HUD & log (left 288x160) + status table (right 512x160).
            const Row(children: [HDDescriptionPanel(), HDStatusPanel()]),
          ],
        ),
        // 지도 칸을 덮는 이름 목록 — 1부의 적 목록(이름만).
        const Positioned(
          left: 0,
          top: HDConfig.mapHeaderHeight,
          width: HDConfig.mapViewportWidth,
          height: HDConfig.mapAreaHeight,
          child: IgnorePointer(child: HDNameListOverlay()),
        ),
        // 지도 화면을 덮는 막 — 컷신의 페이드와 섬광.
        Positioned(
          left: 0,
          top: HDConfig.mapHeaderHeight,
          width: HDConfig.mapViewportWidth,
          height: HDConfig.mapAreaHeight,
          child: IgnorePointer(
            child: ValueListenableBuilder<double>(
              valueListenable: HDFlutterUiHost().screenCover,
              builder: (context, cover, child) => cover <= 0
                  ? const SizedBox.shrink()
                  : Container(
                      color: HDFlutterUiHost().screenCoverColor.withValues(
                        alpha: cover.clamp(0, 1),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
