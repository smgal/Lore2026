import 'package:flutter/material.dart';
import '../../language_text.dart';
import 'package:lore_battle/lore_battle.dart' as lb;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;

import '../../../application/battle_bridge/cm2_battle_adapter.dart';
import '../../../application/language_settings.dart';
import '../../../hd_config.dart';
import '../../../utils/hd_text_utils.dart';

/// 전투 중 지도 위에 교전 거리와 적 목록을 그린다.
const TextStyle _base = TextStyle(
  fontFamily: 'DungGeunMo',
  fontFamilyFallback: HDConfig.scriptFonts,
  fontSize: HDConfig.consoleFontSize,
  height: 1.0,
  color: Color(0xFF808080),
);

Widget _tinted(String markup, {TextStyle? style}) {
  final text = Text.rich(
    HDTextUtils.parseRichText(markup, baseStyle: style ?? _base),
    maxLines: 1,
    overflow: TextOverflow.clip,
    softWrap: false,
  );
  return HDLanguageSettings().selected.usesLocalizedLayout
      ? FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: text,
        )
      : text;
}

Widget _panel({required Widget child, EdgeInsets? padding}) => Container(
  decoration: BoxDecoration(
    color: const Color(0xFF101010),
    border: Border.all(color: const Color(0xFF303030)),
  ),
  padding: padding ?? const EdgeInsets.fromLTRB(6, 4, 6, 4),
  child: child,
);

/// 적 목록 — 이름 색이 남은 생명력을 대략 알려 준다(제8장 8.7).
///
/// * 마커와 번호는 왼쪽에, 거리 열은 오른쪽에 고정한다.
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
  static const double _distanceW = 44;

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
        ? battle.weaponTargets(active).toSet()
        : null;
    final hasDistantEnemies = battle.enemies.any(
      (e) => e.isPresent && e.distanceCells > lb.meleeDistance,
    );
    final picker = enemyPicker;
    final rowStyle = _base;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 5, bottom: 3),
            child: Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: _distanceW,
                child: Center(
                  child: _tinted(
                    bt.paintText(bt.TextColor.lightCyan, '거리'),
                    style: _base.copyWith(fontSize: 13),
                  ),
                ),
              ),
            ),
          ),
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
                  markerChild = HDText(
                    '▶',
                    style: rowStyle.copyWith(color: const Color(0xFFFFFF55)),
                  );
                } else if (hasDistantEnemies && inReach && picker == null) {
                  markerChild = HDText(
                    '▶',
                    style: rowStyle.copyWith(color: const Color(0xFF55FF55)),
                  );
                }

                Widget item = Container(
                  height: 25,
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
                          child: HDText('${i + 1}.', style: rowStyle),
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
                          style: rowStyle,
                        ),
                      ],
                      const SizedBox(width: 4),
                      SizedBox(
                        width: _distanceW,
                        child: Center(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: displayText(bt.enemyDistanceMarker),
                                  style: const TextStyle(
                                    color: Color(0xFF8995AA),
                                    fontSize: 13,
                                  ),
                                ),
                                TextSpan(
                                  text: displayText('${e.distanceCells}'),
                                  style: const TextStyle(
                                    color: Color(0xFFF0F6FF),
                                    fontSize: HDConfig.consoleFontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            style: rowStyle,
                            maxLines: 1,
                            softWrap: false,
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
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: HDText(
                  '공격할 적을 선택하십시오 (↑↓·Enter)',
                  maxLines: 1,
                  softWrap: false,
                  style: _base.copyWith(color: const Color(0xFFFFFF55)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
