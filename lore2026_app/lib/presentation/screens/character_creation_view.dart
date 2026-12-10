import 'package:flutter/material.dart';
import 'package:lore_world/lore_world.dart';

import '../../application/creation_status_data.dart';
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
        listenable: Listenable.merge([HDGameMain(), HDTitleFlow()]),
        builder: (context, _) {
          final main = HDGameMain();
          final titleFlow = HDTitleFlow();
          final epIndex = (main.party.world.episode.number - 1).clamp(0, 2);
          final epTitle = HDTitleFlow.episodeTitles[epIndex];
          final header = main.dialogHeader;
          final status = titleFlow.creationStatus;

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
                  padding: const EdgeInsets.fromLTRB(40, 18, 40, 16),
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
                      if (status != null)
                        CreationStatusSheet(data: status)
                      else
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
                      if (status != null && main.eventLogs.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (final line in main.eventLogs)
                          Text.rich(
                            HDTextUtils.parseRichText(
                              line,
                              baseStyle: _bodyStyle,
                            ),
                          ),
                      ],
                      if (status != null) const Spacer(),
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

/// 시안 A — 좌우 2단 요약 + 20칸 도트 눈금 스탯 시트.
///
/// 아래쪽 조작 팝업(능력치 분배 · 확인 창)으로 시선이 자연스럽게 향하도록
/// 위쪽은 테두리 박스 없는 차분한 청회색 톤으로 정돈하고, 계열(또는 캐릭터 이름)만
/// 좌측 세로 포인트 바로 강조한다.
class CreationStatusSheet extends StatelessWidget {
  const CreationStatusSheet({super.key, required this.data});

  final CreationStatusData data;

  static const Color _labelColor = Color(0xFF8E9DB8);
  static const Color _captionColor = Color(0xFF7C8CA8);
  static const Color _valueColor = Color(0xFFC8D4E6);
  static const Color _valueMaxColor = Color(0xFFE8F2FF);
  static const Color _metaValueColor = Color(0xFFDCE6F5);
  static const Color _dividerColor = Color(0xFF232E47);
  static const Color _badgeBg = Color(0xFF151C2E);
  static const Color _dotFilled = Color(0xFF4E759E);
  static const Color _dotFilledMax = Color(0xFF7FB8E6);
  static const Color _dotEmpty = Color(0xFF1B2336);

  static Color accentColor(Family family) => switch (family) {
    Family.fighter => const Color(0xFFFFD166),
    Family.mage => const Color(0xFF66E3FF),
    Family.elemental => const Color(0xFF7CE8A6),
    Family.giant => const Color(0xFFFF9E75),
    Family.golem => const Color(0xFFC5B4E3),
    Family.dragon => const Color(0xFFFF7A8A),
    Family.unknown => const Color(0xFFB8C4D8),
  };

  @override
  Widget build(BuildContext context) {
    final accent = accentColor(data.family);
    if (data.compactBanner) {
      return _buildCompactBanner(accent);
    }

    final hasSecondary = data.secondaryStats.isNotEmpty;
    final rowGap = hasSecondary ? 5.0 : 9.0;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 좌측: 20칸 도트 눈금 능력치 목록
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < data.primaryStats.length; i++) ...[
                  if (i > 0) SizedBox(height: rowGap),
                  _StatDotRow(entry: data.primaryStats[i]),
                ],
                if (hasSecondary) ...[
                  const SizedBox(height: 9),
                  Container(height: 1, color: _dividerColor),
                  if (data.secondaryCaption != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      data.secondaryCaption!,
                      style: const TextStyle(
                        fontFamily: 'DungGeunMo',
                        color: _captionColor,
                        fontSize: 12,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 5),
                  ] else
                    const SizedBox(height: 9),
                  for (var i = 0; i < data.secondaryStats.length; i++) ...[
                    if (i > 0) SizedBox(height: rowGap),
                    _StatDotRow(entry: data.secondaryStats[i]),
                  ],
                ],
              ],
            ),
          ),
          // 중앙 은은한 구분선
          Container(
            width: 1,
            margin: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
            color: _dividerColor,
          ),
          // 우측: 계열/이름 강조 블록 + 체력 지수 · 마법 지수 · 레벨 3줄 정렬
          SizedBox(
            width: 248,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _badgeBg,
                    border: Border(
                      left: BorderSide(color: accent, width: 3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (data.highlightCaption != null) ...[
                        Text(
                          data.highlightCaption!,
                          style: const TextStyle(
                            fontFamily: 'DungGeunMo',
                            color: _captionColor,
                            fontSize: 12,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        data.highlightTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'DungGeunMo',
                          color: accent,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          height: 1.2,
                        ),
                      ),
                      if (data.highlightSubtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          data.highlightSubtitle!,
                          style: const TextStyle(
                            fontFamily: 'DungGeunMo',
                            color: _labelColor,
                            fontSize: 13,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (data.meta.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < data.meta.length; i++) ...[
                          if (i > 0) const SizedBox(height: 7),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                data.meta[i].label,
                                style: const TextStyle(
                                  fontFamily: 'DungGeunMo',
                                  color: _labelColor,
                                  fontSize: 15,
                                  height: 1.2,
                                ),
                              ),
                              Text(
                                data.meta[i].value,
                                style: const TextStyle(
                                  fontFamily: 'DungGeunMo',
                                  color: _metaValueColor,
                                  fontSize: 16,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBanner(Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _badgeBg,
        border: Border(
          left: BorderSide(color: accent, width: 3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (data.highlightCaption != null) ...[
            Text(
              data.highlightCaption!,
              style: const TextStyle(
                fontFamily: 'DungGeunMo',
                color: _captionColor,
                fontSize: 13,
                height: 1.2,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Text(
            data.highlightTitle,
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
          if (data.highlightSubtitle != null) ...[
            const Spacer(),
            Text(
              data.highlightSubtitle!,
              style: const TextStyle(
                fontFamily: 'DungGeunMo',
                color: _labelColor,
                fontSize: 14,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatDotRow extends StatelessWidget {
  const _StatDotRow({required this.entry});

  final CreationStatEntry entry;

  @override
  Widget build(BuildContext context) {
    final max = entry.max > 0 ? entry.max : 20;
    final clamped = entry.value.clamp(0, max);
    final isMax = clamped >= max;

    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(
            entry.label,
            style: const TextStyle(
              fontFamily: 'DungGeunMo',
              color: CreationStatusSheet._labelColor,
              fontSize: 15,
              height: 1.15,
            ),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              for (var i = 1; i <= max; i++)
                Container(
                  width: 7,
                  height: 9,
                  margin: EdgeInsets.only(
                    right: (i == max)
                        ? 0
                        : (i % 5 == 0)
                            ? 5
                            : 2,
                  ),
                  color: i <= clamped
                      ? (isMax
                          ? CreationStatusSheet._dotFilledMax
                          : CreationStatusSheet._dotFilled)
                      : CreationStatusSheet._dotEmpty,
                ),
            ],
          ),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '${entry.value}',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              color: isMax
                  ? CreationStatusSheet._valueMaxColor
                  : CreationStatusSheet._valueColor,
              fontSize: 15,
              fontWeight: isMax ? FontWeight.bold : FontWeight.normal,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
  }
}
