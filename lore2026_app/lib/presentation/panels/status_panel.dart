import 'package:flutter/material.dart';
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
  static const Color emptyBorder = Color(0xFF161E30);
  static const Color assistantBg = Color(0xFF1E1438);
  static const Color assistantBgEmpty = Color(0xFF150F26);
  static const Color assistantBorder = Color(0xFF3A2A5A);

  static const Color headerText = Color(0xFF55FFFF);
  static const Color rowText = Color(0xFFF0F6FF);
  static const Color classText = Color(0xFF8E9DB8);
  static const Color maxNumText = Color(0xFF6D7F9E);
  static const Color mpText = Color(0xFF88CCFF);
  static const Color mpMaxText = Color(0xFF586A8A);
  static const Color badText = Color(0xFFFF5555);

  static const Color barBg = Color(0xFF091020);
  static const Color barBorder = Color(0xFF263654);
  static const Color hpHigh = Color(0xFF52D68A);
  static const Color hpMid = Color(0xFFFFD166);
  static const Color hpLow = Color(0xFFFF5555);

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

/// 확장 캐릭터 상태표 (우하단 512×160) — 1~6번 칸의 이름 · 계급 · 생명력 · 마력 · 상태.
///
/// * 본문 텍스트는 모두 16px([HDConfig.statusFontSize])을 유지한다.
/// * 6번은 보조 일원 칸이라 보라색 바탕/테두리로 구분한다.
/// * 숨겨진 동료(반역 루트 · 지하 묘)는 빈칸으로 보인다.
/// * 마력이 없는 사람(마법사 계열·전사가 아닌 사람)은 마력 칸이 빈다.
/// * 전투 중에는 실시간 수치, 이름 앞의 열 배지, 현재 차례 강조를 표시한다.
class HDStatusPanel extends StatelessWidget {
  const HDStatusPanel({super.key});

  static const double _nameW = 122;
  static const double _classW = 72;
  static const double _hpW = 138;
  static const double _mpW = 76;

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
        listenable: Listenable.merge([HDGameMain().party, adapter]),
        builder: (context, child) {
          final world = HDGameMain().party.world;
          final battle = adapter.active;
          final activeSlot = adapter.activeSlot;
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
                      _header('계급', _classW),
                      _header('생명력', _hpW),
                      _header('마력', _mpW, right: true, rightPad: 8),
                      const Expanded(
                        child: Text(
                          '상태',
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: 'DungGeunMo',
                            color: _StatusPalette.headerText,
                            fontSize: 13,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (var seat = 0; seat < Seat.count; seat++)
                _row(
                  world.member(seat),
                  live: live[seat],
                  episode: world.episode,
                  isAssistant: seat == Seat.assistant,
                  isActiveTurn: battle != null && activeSlot == seat,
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
      child: Text(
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

  Widget _row(
    Member? m, {
    lb.CombatantView? live,
    required Episode episode,
    required bool isAssistant,
    required bool isActiveTurn,
  }) {
    final filled = m != null || live != null;
    final Color? bg = isActiveTurn
        ? _StatusPalette.activeBg
        : isAssistant
        ? (filled
              ? _StatusPalette.assistantBg
              : _StatusPalette.assistantBgEmpty)
        : (filled ? _StatusPalette.partyBg : null);
    final Color border = isActiveTurn
        ? _StatusPalette.activeBorder
        : isAssistant
        ? _StatusPalette.assistantBorder
        : (filled ? _StatusPalette.partyBorder : _StatusPalette.emptyBorder);

    final name = m != null
        ? wt.memberName(m, episode: episode)
        : (live != null ? bt.memberDisplayName(live.snapshot) : '');
    final role = m != null ? wt.className(m) : '';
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

    final stateText = filled ? wt.conditionName(condition) : '';
    final stateColor = condition == Condition.good
        ? _StatusPalette.rowText
        : _StatusPalette.badText;

    return Container(
      height: 21,
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border, width: 0.5),
      ),
      child: Row(
        children: [
          _nameCell(name, rank: live?.rank),
          _classCell(filled ? role : ''),
          _hpCell(filled: filled, hp: hp, maxHp: maxHp),
          _mpCell(filled: filled && hasMagicPool, mp: mp, maxMp: maxMp),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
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
  }

  /// [Member.condition] 과 같은 순서 — 죽음 > 의식 불명 > 중독 > 좋음.
  static Condition _conditionOf(lb.CombatantView c) {
    if (c.dead > 0) return Condition.dead;
    if (c.unconscious > 0) return Condition.unconscious;
    if (c.poison > 0) return Condition.poisoned;
    return Condition.good;
  }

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
                child: Text(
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
                  child: Text(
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

  Widget _classCell(String role) {
    return SizedBox(
      width: _classW,
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              role,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontFamily: 'DungGeunMo',
                color: _StatusPalette.classText,
                fontSize: HDConfig.statusFontSize,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hpCell({required bool filled, required int hp, required int maxHp}) {
    if (!filled) return const SizedBox(width: _hpW);
    final ratio = maxHp > 0 ? (hp / maxHp).clamp(0.0, 1.0) : 0.0;
    final barColor = ratio <= 0.35
        ? _StatusPalette.hpLow
        : ratio <= 0.70
        ? _StatusPalette.hpMid
        : _StatusPalette.hpHigh;

    return SizedBox(
      width: _hpW,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 6,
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
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$hp',
                        style: const TextStyle(
                          fontFamily: 'DungGeunMo',
                          color: _StatusPalette.rowText,
                          fontSize: HDConfig.statusFontSize,
                          height: 1.0,
                        ),
                      ),
                      if (maxHp > 0)
                        TextSpan(
                          text: '/$maxHp',
                          style: const TextStyle(
                            fontFamily: 'DungGeunMo',
                            color: _StatusPalette.maxNumText,
                            fontSize: HDConfig.statusFontSize,
                            height: 1.0,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mpCell({required bool filled, required int mp, required int maxMp}) {
    if (!filled) return const SizedBox(width: _mpW);
    return SizedBox(
      width: _mpW,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$mp',
                    style: const TextStyle(
                      fontFamily: 'DungGeunMo',
                      color: _StatusPalette.mpText,
                      fontSize: HDConfig.statusFontSize,
                      height: 1.0,
                    ),
                  ),
                  if (maxMp > 0)
                    TextSpan(
                      text: '/$maxMp',
                      style: const TextStyle(
                        fontFamily: 'DungGeunMo',
                        color: _StatusPalette.mpMaxText,
                        fontSize: HDConfig.statusFontSize,
                        height: 1.0,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    );
  }
}
