import 'package:flutter/material.dart';

import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';

/// 최초 타이틀 화면 — 본 게임 화면(지도·일행 상태표·대화창)과 완전히 분리된
/// 800×480 독립 뷰.
///
/// 원작(`MYSTTITL.PAS` / `DARKTITL.PAS`)처럼 상단에 제목을 두고, 하단 중앙에
/// 메뉴(`HDWindowLayer`) 또는 제작 개요·안내 문장을 띄운다.
class TitleScreenView extends StatelessWidget {
  const TitleScreenView({super.key, this.error});

  /// 맵을 불러오다 실패했을 때의 까닭. 있으면 제목 아래에 적는다.
  final String? error;

  static const TextStyle _logStyle = TextStyle(
    fontFamily: 'DungGeunMo',
    color: Color(0xFFE0E0E0),
    fontSize: HDConfig.consoleFontSize,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: HDConfig.gameScreenWidth,
      height: HDConfig.gameScreenHeight,
      decoration: const BoxDecoration(
        color: Color(0xFF0A0A12),
        border: Border(
          top: BorderSide(color: Color(0xFF4A4A5A), width: 2),
          left: BorderSide(color: Color(0xFF4A4A5A), width: 2),
          right: BorderSide(color: Color(0xFF1A1A24), width: 2),
          bottom: BorderSide(color: Color(0xFF1A1A24), width: 2),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
      child: ListenableBuilder(
        listenable: HDGameMain(),
        builder: (context, _) {
          final main = HDGameMain();
          final hasLogs = main.eventLogs.isNotEmpty || main.isWaitingForKey;

          return Column(
            children: [
              // 상단 타이틀 배너
              const SizedBox(height: 8),
              Text(
                '또 다른 지식의 성전',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.amber.shade300,
                  fontSize: 38,
                  height: 1.15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '— 3부작 —',
                style: TextStyle(
                  color: Color(0xFF55FFFF),
                  fontSize: 18,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '1993 또 다른 지식의 성전   ·   1994 다크 메이지 실리안 카미너스   ·   1995 비전 속으로',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ],
              const SizedBox(height: 14),
              const Divider(color: Color(0xFF2A2A3E), height: 1),
              // 하단 영역 — 제작 개요 / 안내 문장이 있으면 중앙 상자에 표시,
              // 아니면 HDWindowLayer 의 타이틀 메뉴가 이 위에 놓인다.
              Expanded(
                child: hasLogs
                    ? Center(
                        child: Container(
                          width: 640,
                          margin: const EdgeInsets.symmetric(vertical: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141422),
                            border: Border.all(
                              color: const Color(0xFF485888),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final line in main.eventLogs)
                                        Text.rich(
                                          HDTextUtils.parseRichText(
                                            line,
                                            baseStyle: _logStyle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              if (main.isWaitingForKey) ...[
                                const SizedBox(height: 12),
                                Text(
                                  '계속하려면 누르십시오 ...',
                                  style: _logStyle.copyWith(
                                    color: const Color(0xFFFFFF55),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : const Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            '↑↓ 이동   ·   Enter 선택',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
