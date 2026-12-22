import 'package:flutter/material.dart';
import '../language_text.dart';
import 'package:lore_battle/lore_battle.dart' as lb;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' as wt;

import '../../application/battle_bridge/cm2_battle_adapter.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';

/// Colours for the expanded bottom-right character status table (512×160).
class _StatusPalette {
  static const Color panelBg = Color(0xFF060A14);
  static const Color panelBorder = Color(0xFF253456);
  static const Color partyBg = Color(0xFF101A2E);
  static const Color partyBorder = Color(0xFF253456);
  static const Color activeBg = Color(0xFF1A2D4D);
  static const Color activeBorder = Color(0xFF55FFFF);
  static const Color inspectedBg = Color(0xFF162540);
  static const Color inspectedBorder = Color(0xFF55AAFF);
  static const Color emptyBorder = Color(0xFF161E30);
  static const Color assistantBg = Color(0xFF1E1438);
  static const Color assistantBgEmpty = Color(0xFF150F26);
  static const Color assistantBorder = Color(0xFF3A2A5A);

  static const Color headerText = Color(0xFF55FFFF);
  static const Color statusHeaderText = Color(0xFFFF9E55);
  static const Color rowText = Color(0xFFF0F6FF);
  static const Color mutedNum = Color(0xFF4B5A78);
  static const Color acText = Color(0xFF88CCFF);
  static const Color levelText = Color(0xFFFFD166);
  static const Color poisonText = Color(0xFFFFD166);
  static const Color unconsciousText = Color(0xFFFF9E55);
  static const Color badText = Color(0xFFFF5555);

  static const Color barBg = Color(0xFF091020);
  static const Color barBorder = Color(0xFF263654);
  static const Color hpHigh = Color(0xFF52D68A);
  static const Color hpMid = Color(0xFFFFD166);
  static const Color hpLow = Color(0xFFFF5555);
  static const Color mpFill = Color(0xFF55AAFF);

  static Color rankText(int rank) => switch (rank) {
    1 => const Color(0xFF55FFFF),
    2 => const Color(0xFF88AAEE),
    _ => const Color(0xFF8888BB),
  };

  static Color rankBg(int rank) => switch (rank) {
    1 => const Color(0xFF1A3A55),
    2 => const Color(0xFF1C2844),
    _ => const Color(0xFF1D1B33),
  };
}

/// 확장 캐릭터 상태표 (우하단 512×160) — 1~6번 칸의 이름 · 생명력 · 마력 · 방어 · 레벨 · 상태.
///
/// * 본문 텍스트는 모두 16px([HDConfig.statusFontSize])을 유지한다.
/// * 6번은 보조 일원 칸이라 보라색 바탕/테두리로 구분한다.
/// * 숨겨진 동료(반역 루트 · 지하 묘)는 빈칸으로 보인다.
/// * 생명력·마력은 숫자 없이 그래프로만 표시하고, 마력이 없는 인물은 마력 칸을 비운다.
/// * 상태는 2글자(좋음 · 중독 · 기절 · 죽음)로 표시한다.
/// * 전투 중에는 실시간 수치, 이름 앞의 열 배지, 현재 차례 강조를 표시한다.
class HDStatusPanel extends StatelessWidget {
  const HDStatusPanel({super.key});

  static const double _nameW = 148;
  static const double _hpW = 104;
  static const double _mpW = 92;
  static const double _acW = 46;
  static const double _lvW = 46;
  static const double _poisonW = 60;
  static const double _unconsciousW = 62;
  static const double _deadW = 62;

  @override
  Widget build(BuildContext context) {
    final adapter = HDCm2BattleAdapter();
    return Container(
      width: HDConfig.statusPanelWidth,
      height: HDConfig.statusPanelHeight,
      decoration: BoxDecoration(
        color: _StatusPalette.panelBg,
        border: Border.all(color: _StatusPalette.panelBorder, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          HDGameMain(),
          HDGameMain().party,
          adapter,
        ]),
        builder: (context, child) {
          final game = HDGameMain();
          final world = game.party.world;
          final battle = adapter.active;
          final activeSlot = adapter.activeSlot;
          final showHealth =
              battle == null && game.statusPaneMode == HDStatusPaneMode.health;
          final inspectedSeat =
              game.infoPaneMode == HDInfoPaneMode.characterStatus
              ? game.infoPaneSeat
              : null;
          final live = <int, lb.CombatantView>{
            if (battle != null)
              for (final c in battle.party)
                if (c.isPresent) c.slot: c,
          };
          return Column(
            children: [
              SizedBox(
                height: 19,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      _header('이름', _nameW),
                      _header('생명력', _hpW),
                      if (showHealth) ...[
                        _header('중독', _poisonW, right: true, rightPad: 12),
                        _header('기절', _unconsciousW, right: true, rightPad: 12),
                        _header('죽음', _deadW, right: true, rightPad: 12),
                      ] else ...[
                        _header('마력', _mpW),
                        _header('방어', _acW, right: true, rightPad: 10),
                        _header('레벨', _lvW, right: true, rightPad: 10),
                      ],
                      Expanded(
                        child: _statusHeader(
                          showHealth: showHealth,
                          enabled: battle == null,
                          onTap: game.toggleHealthStatus,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (var seat = 0; seat < Seat.count; seat++)
                _row(
                  seat,
                  world.member(seat),
                  live: live[seat],
                  episode: world.episode,
                  isAssistant: seat == Seat.assistant,
                  isActiveTurn: battle != null && activeSlot == seat,
                  isInspected: inspectedSeat == seat,
                  showHealth: showHealth,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(
    String text,
    double width, {
    bool right = false,
    double rightPad = 0,
  }) => SizedBox(
    width: width,
    child: Padding(
      padding: EdgeInsets.only(right: rightPad),
      child: HDText(
        text,
        textAlign: right ? TextAlign.right : TextAlign.left,
        maxLines: 1,
        softWrap: false,
        style: const TextStyle(
          fontFamily: 'DungGeunMo',
          color: _StatusPalette.headerText,
          fontSize: 13,
          height: 1.0,
        ),
      ),
    ),
  );

  Widget _statusHeader({
    required bool showHealth,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final label = HDText(
      '상태',
      textAlign: TextAlign.right,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: 'DungGeunMo',
        color: _StatusPalette.statusHeaderText,
        fontSize: 13,
        height: 1.0,
      ),
    );
    if (!enabled) return label;
    return Tooltip(
      message: displayText(showHealth ? '기본 상태표로' : '건강 상태표 보기'),
      waitDuration: const Duration(milliseconds: 350),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('status_header_toggle'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Align(alignment: Alignment.centerRight, child: label),
        ),
      ),
    );
  }

  Widget _row(
    int seat,
    Member? m, {
    lb.CombatantView? live,
    required Episode episode,
    required bool isAssistant,
    required bool isActiveTurn,
    required bool isInspected,
    required bool showHealth,
  }) {
    final filled = m != null || live != null;
    final Color? bg = isActiveTurn
        ? _StatusPalette.activeBg
        : isInspected
        ? _StatusPalette.inspectedBg
        : isAssistant
        ? (filled
              ? _StatusPalette.assistantBg
              : _StatusPalette.assistantBgEmpty)
        : (filled ? _StatusPalette.partyBg : null);
    final Color border = isActiveTurn
        ? _StatusPalette.activeBorder
        : isInspected
        ? _StatusPalette.inspectedBorder
        : isAssistant
        ? _StatusPalette.assistantBorder
        : (filled ? _StatusPalette.partyBorder : _StatusPalette.emptyBorder);

    final name = m != null
        ? wt.memberDisplayName(m, episode: episode)
        : (live != null ? bt.memberDisplayName(live.snapshot) : '');
    final ac = live?.ac ?? m?.ac ?? 0;
    final level = m?.level ?? live?.snapshot.level ?? 0;
    final hp = live?.hp ?? m?.hp ?? 0;
    final maxHp = live?.snapshot.maxHp ?? m?.maxHp ?? 0;
    final mp = live?.mp ?? m?.mp ?? 0;
    final maxMp = live?.snapshot.maxMp ?? m?.maxMp ?? 0;
    final hasMagicPool = m != null
        ? m.hasMagicPool
        : (live != null && live.snapshot.maxMp > 0);
    final condition = live != null
        ? _conditionOf(live)
        : (m?.condition ?? Condition.good);

    final stateText = filled ? _shortConditionName(condition) : '';
    final stateColor = condition == Condition.good
        ? _StatusPalette.rowText
        : _StatusPalette.badText;

    final rowBox = Container(
      key: Key('status_row_$seat'),
      height: 21,
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(
          color: border,
          width: (isActiveTurn || isInspected) ? 1.0 : 0.5,
        ),
      ),
      child: Row(
        children: [
          _nameCell(name, rank: live?.rank),
          _hpCell(seat: seat, filled: filled, hp: hp, maxHp: maxHp),
          if (showHealth) ...[
            _numCell(
              width: _poisonW,
              rightPad: 12,
              filled: filled,
              value: m?.poison ?? 0,
              color: (m?.poison ?? 0) > 0
                  ? _StatusPalette.poisonText
                  : _StatusPalette.mutedNum,
            ),
            _numCell(
              width: _unconsciousW,
              rightPad: 12,
              filled: filled,
              value: m?.unconscious ?? 0,
              color: (m?.unconscious ?? 0) > 0
                  ? _StatusPalette.unconsciousText
                  : _StatusPalette.mutedNum,
            ),
            _numCell(
              width: _deadW,
              rightPad: 12,
              filled: filled,
              value: m?.dead ?? 0,
              color: (m?.dead ?? 0) > 0
                  ? _StatusPalette.badText
                  : _StatusPalette.mutedNum,
            ),
          ] else ...[
            _mpCell(
              seat: seat,
              filled: filled && hasMagicPool,
              mp: mp,
              maxMp: maxMp,
            ),
            _numCell(
              width: _acW,
              filled: filled,
              value: ac,
              color: _StatusPalette.acText,
            ),
            _numCell(
              width: _lvW,
              filled: filled,
              value: level,
              color: _StatusPalette.levelText,
            ),
          ],
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: HDText(
                  stateText,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'DungGeunMo',
                    color: stateColor,
                    fontSize: HDConfig.statusFontSize,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (m == null) return rowBox;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => HDGameMain().inspectCharacter(seat),
        child: rowBox,
      ),
    );
  }

  /// [Member.condition] 과 같은 순서 — 죽음 > 의식 불명 > 중독 > 좋음.
  static Condition _conditionOf(lb.CombatantView c) {
    if (c.dead > 0) return Condition.dead;
    if (c.unconscious > 0) return Condition.unconscious;
    if (c.poison > 0) return Condition.poisoned;
    return Condition.good;
  }

  /// 우하단 상태표용 2글자 상태 표기.
  static String _shortConditionName(Condition c) => switch (c) {
    Condition.good => '좋음',
    Condition.poisoned => '중독',
    Condition.unconscious => '기절',
    Condition.dead => '죽음',
  };

  Widget _nameCell(String name, {int? rank}) {
    return SizedBox(
      width: _nameW,
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Row(
          children: [
            if (rank != null)
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: _StatusPalette.rankBg(rank),
                  borderRadius: BorderRadius.circular(2),
                ),
                alignment: Alignment.center,
                child: HDText(
                  '$rank',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'DungGeunMo',
                    color: _StatusPalette.rankText(rank),
                    fontSize: 11,
                    height: 1.0,
                  ),
                ),
              ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: HDText(
                    name,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontFamily: 'DungGeunMo',
                      color: _StatusPalette.rowText,
                      fontSize: HDConfig.statusFontSize,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numCell({
    required double width,
    required bool filled,
    required int value,
    required Color color,
    double rightPad = 10,
  }) {
    if (!filled) return SizedBox(width: width);
    return SizedBox(
      width: width,
      child: Padding(
        padding: EdgeInsets.only(right: rightPad),
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: HDText(
              '$value',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: 'DungGeunMo',
                color: color,
                fontSize: HDConfig.statusFontSize,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hpCell({
    required int seat,
    required bool filled,
    required int hp,
    required int maxHp,
  }) {
    if (!filled) return const SizedBox(width: _hpW);
    final ratio = maxHp > 0 ? (hp / maxHp).clamp(0.0, 1.0) : 0.0;
    final barColor = ratio <= 0.35
        ? _StatusPalette.hpLow
        : ratio <= 0.70
        ? _StatusPalette.hpMid
        : _StatusPalette.hpHigh;

    return SizedBox(
      width: _hpW,
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            key: Key('hp_bar_$seat'),
            width: 92,
            height: 8,
            decoration: BoxDecoration(
              color: _StatusPalette.barBg,
              border: Border.all(color: _StatusPalette.barBorder, width: 1),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: ratio,
              child: ColoredBox(color: barColor),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mpCell({
    required int seat,
    required bool filled,
    required int mp,
    required int maxMp,
  }) {
    if (!filled) return const SizedBox(width: _mpW);
    final ratio = maxMp > 0 ? (mp / maxMp).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: _mpW,
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            key: Key('mp_bar_$seat'),
            width: 80,
            height: 8,
            decoration: BoxDecoration(
              color: _StatusPalette.barBg,
              border: Border.all(color: _StatusPalette.barBorder, width: 1),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: ratio,
              child: const ColoredBox(color: _StatusPalette.mpFill),
            ),
          ),
        ),
      ),
    );
  }
}
