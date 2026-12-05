import 'package:flutter/material.dart';

import '../../application/title_flow.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';

/// 캐릭터 생성 화면 — 여는 글 · 이름/성별 · 성격 질문 · 능력치 · 계급/기술치 ·
/// 제1부 초기 동료 선택을 본 게임 4분할 UI 없이 독립된 800×480 뷰에서 진행한다.
class CharacterCreationView extends StatelessWidget {
  const CharacterCreationView({super.key});

  static const TextStyle _bodyStyle = TextStyle(
    fontFamily: 'DungGeunMo',
    color: Color(0xFFE4E4E4),
    fontSize: HDConfig.consoleFontSize,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: HDConfig.gameScreenWidth,
      height: HDConfig.gameScreenHeight,
      decoration: const BoxDecoration(
        color: Color(0xFF0E121E),
        border: Border(
          top: BorderSide(color: Color(0xFF3E4C6E), width: 2),
          left: BorderSide(color: Color(0xFF3E4C6E), width: 2),
          right: BorderSide(color: Color(0xFF181E30), width: 2),
          bottom: BorderSide(color: Color(0xFF181E30), width: 2),
        ),
      ),
      child: ListenableBuilder(
        listenable: HDGameMain(),
        builder: (context, _) {
          final main = HDGameMain();
          final epIndex = (main.party.world.episode.number - 1).clamp(0, 2);
          final epTitle = HDTitleFlow.episodeTitles[epIndex];
          final header = main.dialogHeader;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 바
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  color: Color(0xFF161D30),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF324066), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '캐릭터 만들기',
                      style: TextStyle(
                        color: Colors.amber.shade300,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      epTitle,
                      style: const TextStyle(
                        color: Color(0xFF55FFFF),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              // 본문 영역
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 20, 40, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (header.isNotEmpty) ...[
                        Text.rich(
                          HDTextUtils.parseRichText(
                            header,
                            baseStyle: _bodyStyle.copyWith(
                              color: const Color(0xFF55FFFF),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final line in main.eventLogs)
                              Text.rich(
                                HDTextUtils.parseRichText(
                                  line,
                                  baseStyle: _bodyStyle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (main.isWaitingForKey)
                        Text(
                          '계속하려면 누르십시오 ...',
                          style: _bodyStyle.copyWith(
                            color: const Color(0xFFFFFF55),
                          ),
                        ),
                    ],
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
