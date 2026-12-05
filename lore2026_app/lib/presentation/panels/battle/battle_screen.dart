import 'package:flutter/material.dart';
import 'package:lore_battle/lore_battle.dart' as lb;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;

import '../../../application/battle_bridge/cm2_battle_adapter.dart';
import '../../../utils/hd_text_utils.dart';

/// 전투 중 맵 자리에 겹치는 두 조각 — 대열 · 적 목록.
///
/// 원작은 전투가 시작되면 맵 화면을 검게 지우고 적 목록을 그 자리에 쓴다
/// (제13장 13.1). 그 자리에 대열(간격과 열)을 더했다 — 하다르 전투 뼈대의
/// 위치 규칙이 로어 전투에도 그대로 있기 때문이다. 일행의 열과 사거리는
/// 아래 상태 창(`HDStatusPanel`)에 통합하고, 문장은 대화 창으로 간다
/// (`HDBattleRunner`).
const TextStyle _base = TextStyle(
  fontFamily: 'DungGeunMo',
  fontSize: 13,
  height: 1.2,
  color: Color(0xFF808080),
);

Widget _tinted(String markup, {TextStyle? style}) => Text.rich(
  HDTextUtils.parseRichText(markup, baseStyle: style ?? _base),
  maxLines: 1,
  overflow: TextOverflow.clip,
  softWrap: false,
);

Widget _panel({required Widget child, EdgeInsets? padding}) => Container(
  decoration: BoxDecoration(
    color: const Color(0xFF101010),
    border: Border.all(color: const Color(0xFF303030)),
  ),
  padding: padding ?? const EdgeInsets.fromLTRB(6, 4, 6, 4),
  child: child,
);

/// 대열 — 앞열이 가운데로 오게 양쪽을 마주 세우고 그 사이에 간격을 그린다.
class HDFormationStrip extends StatelessWidget {
  const HDFormationStrip({super.key, required this.battle});

  final lb.BattleView battle;

  String _side(Map<int, int> countByRank, {required bool enemySide}) {
    final parts = <String>[];
    for (final r in enemySide ? [1, 2, 3] : [3, 2, 1]) {
      final n = countByRank[r] ?? 0;
      if (n == 0) continue;
      parts.add('${bt.paintText(bt.TextColor.lightBlue, "$r열")}×$n');
    }
    return parts.isEmpty ? '—' : parts.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final party = <int, int>{};
    for (final c in battle.party) {
      if (c.isPresent && c.dead == 0) party[c.rank] = (party[c.rank] ?? 0) + 1;
    }
    final enemies = <int, int>{};
    for (final e in battle.enemies) {
      if (e.isPresent) enemies[e.rank] = (enemies[e.rank] ?? 0) + 1;
    }
    // 간격은 화살표 길이로도 보인다 — 숫자보다 먼저 읽힌다.
    final arrow = '←${"─" * (battle.gap * 2 + 1)}→';
    return _panel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: _tinted(
        '일행 ${_side(party, enemySide: false)} '
        '${bt.paintText(bt.TextColor.yellow, "$arrow${battle.gap}")} '
        '${_side(enemies, enemySide: true)} 적',
      ),
    );
  }
}

/// [c] 가 지금 가진 무기로 사거리 손해 없이 닿는 적의 0-based 인덱스 목록.
List<int> reachableEnemyIndices(lb.BattleView battle, lb.CombatantView c) {
  if (!c.isPresent || !c.isConscious) return const [];
  final reachable = <int>[];
  for (var i = 0; i < battle.enemies.length; i++) {
    final e = battle.enemies[i];
    if (!e.isPresent) continue;
    final distance = lb.distanceBetween(
      gap: battle.gap,
      attackerRank: c.rank,
      targetRank: e.rank,
    );
    if (lb.chooseAttack(c.weapon, distance).shortfall(distance) == 0) {
      reachable.add(i);
    }
  }
  return reachable;
}

/// 적 목록 — 이름 색이 남은 생명력을 대략 알려 준다(제8장 8.7).
///
/// * 마커 · 번호 · 이름 · 열을 고정 폭 칸으로 분리해 전투 중 상태가 바뀌어도
///   적 이름의 X 좌표가 한 픽셀도 흔들리지 않게 유지한다.
/// * [activeSlot] 이 주어지면 그 대원의 무기 사거리에 닿는 적에 표시를 달고
///   닿지 않는 적은 살짝 어둡게 눌러 보인다.
/// * [enemyPicker] 가 주어지면 별도 팝업 메뉴 대신 이 목록에서 공격 가능한
///   적만 대상으로 바로 포커스·선택할 수 있다.
class HDEnemyPane extends StatelessWidget {
  const HDEnemyPane({
    super.key,
    required this.battle,
    this.activeSlot,
    this.enemyPicker,
    this.onSelectEnemy,
  });

  final lb.BattleView battle;
  final int? activeSlot;
  final HDBattleEnemyPicker? enemyPicker;
  final void Function(int enemyIndex)? onSelectEnemy;

  static const double _markerW = 18;
  static const double _numberW = 24;
  static const double _rankW = 28;

  @override
  Widget build(BuildContext context) {
    final order = bt.enemiesInDisplayOrder(battle);
    lb.CombatantView? active;
    if (activeSlot != null) {
      for (final c in battle.party) {
        if (c.slot == activeSlot && c.isPresent) {
          active = c;
          break;
        }
      }
    }
    final reachable = active != null
        ? reachableEnemyIndices(battle, active).toSet()
        : null;
    final picker = enemyPicker;
    final rowStyle = _base.copyWith(fontSize: 14);

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: order.length,
              itemBuilder: (context, row) {
                final i = order[row];
                final e = battle.enemies[i];
                final color = bt.enemyNameColor(
                  hp: e.hp,
                  unconscious: e.unconscious,
                  dead: e.dead,
                  episode: e.episode,
                  alwaysBright: e.showsAsClone,
                );
                final state = e.dead > 0
                    ? '죽음'
                    : e.unconscious > 0
                    ? '의식 불명'
                    : '';
                final inReach = reachable != null && reachable.contains(i);
                final isSelectable = picker != null && picker.contains(i);
                final isFocused =
                    picker != null && picker.selectedEnemyIndex == i;

                final double opacity;
                if (picker != null) {
                  opacity = isSelectable ? 1.0 : 0.35;
                } else if (reachable != null && e.isPresent && !inReach) {
                  opacity = 0.55;
                } else {
                  opacity = 1.0;
                }

                Widget markerChild = const SizedBox.shrink();
                if (isFocused) {
                  markerChild = Text(
                    '▶',
                    style: rowStyle.copyWith(color: const Color(0xFFFFFF55)),
                  );
                } else if (inReach) {
                  markerChild = Text(
                    '▶',
                    style: rowStyle.copyWith(color: const Color(0xFF55FF55)),
                  );
                }

                Widget item = Container(
                  height: 22,
                  margin: const EdgeInsets.only(bottom: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? const Color(0xFF24385E)
                        : Colors.transparent,
                    border: Border.all(
                      color: isFocused
                          ? const Color(0xFFFFFF55)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: _markerW,
                        child: Center(child: markerChild),
                      ),
                      SizedBox(
                        width: _numberW,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text('${i + 1}.', style: rowStyle),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _tinted(
                              bt.paintText(color, bt.enemyDisplayName(e)),
                              style: rowStyle,
                            ),
                          ),
                        ),
                      ),
                      if (state.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        _tinted(
                          bt.paintText(bt.TextColor.darkGray, state),
                          style: rowStyle.copyWith(fontSize: 12),
                        ),
                      ],
                      const SizedBox(width: 4),
                      SizedBox(
                        width: _rankW,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _tinted(
                            bt.paintText(bt.TextColor.lightBlue, '${e.rank}열'),
                            style: rowStyle,
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                if (opacity < 1.0) {
                  item = Opacity(opacity: opacity, child: item);
                }
                if (isSelectable && onSelectEnemy != null) {
                  item = MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelectEnemy!(i),
                      child: item,
                    ),
                  );
                }
                return item;
              },
            ),
          ),
          if (picker != null)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF1A2846),
                border: Border.all(color: const Color(0xFF55FFFF), width: 0.8),
              ),
              child: Text(
                '공격할 적을 선택하십시오 (↑↓·Enter)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _base.copyWith(
                  fontSize: 12,
                  color: const Color(0xFFFFFF55),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
