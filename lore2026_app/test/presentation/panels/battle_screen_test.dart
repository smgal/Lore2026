import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_battle/lore_battle.dart' as lb;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;
import 'package:lore2026_app/application/battle_bridge/cm2_battle_adapter.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/presentation/panels/battle/battle_screen.dart';

void main() {
  testWidgets('distance column stays visible when all enemies close in', (
    tester,
  ) async {
    final battle = lb.Battle(
      const lb.BattleSetup(
        party: [
          lb.CombatantSnapshot(slot: 0, name: 'Knight', hp: 1000, maxHp: 1000),
        ],
        enemyKeys: ['orc_warrior', 'orc_king'],
        enemyOverrides: {1: lb.EnemyOverride(distanceCells: 2)},
        enemyActsFirst: true,
        seed: 1,
      ),
      rng: lb.ScriptedRng([0], repeat: true),
    );
    Future<void> showEnemies({HDBattleEnemyPicker? picker}) =>
        tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: HDConfig.mapViewportWidth,
                height: HDConfig.mapAreaHeight,
                child: HDEnemyPane(
                  battle: battle.view,
                  activeSlot: picker == null ? null : 0,
                  enemyPicker: picker,
                ),
              ),
            ),
          ),
        );

    await showEnemies();
    final heading = find.text('거리', findRichText: true);
    final melee = find.text('↔1', findRichText: true);
    final distant = find.text('↔2', findRichText: true);
    expect(heading, findsOneWidget);
    expect(melee, findsOneWidget);
    expect(distant, findsOneWidget);
    expect(tester.getCenter(heading).dx, tester.getCenter(distant).dx);

    while (battle.pendingDecision == null && !battle.isFinished) {
      battle.advance();
    }
    expect(battle.round, 2);
    battle.applyCommand(const lb.ChooseAction(0, lb.BattleAction.attack));
    final targets = battle.pendingDecision! as lb.EnemyTargetDecision;
    await showEnemies(picker: HDBattleEnemyPicker(targets.enemyIndices));

    expect(heading, findsOneWidget);
    expect(melee, findsNWidgets(2));
    expect(distant, findsNothing);
    expect(tester.getCenter(heading).dx, tester.getCenter(melee.last).dx);

    final distanceLabel = tester.widget<Text>(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is Text && widget.textSpan?.toPlainText() == '↔1',
          )
          .first,
    );
    final spans = (distanceLabel.textSpan! as TextSpan).children!;
    final arrowStyle = spans.first.style!;
    final numberStyle = spans.last.style!;
    expect(
      numberStyle.color!.computeLuminance(),
      greaterThan(arrowStyle.color!.computeLuminance()),
    );
    expect(numberStyle.fontSize, 16.0);
    expect(numberStyle.fontSize, greaterThan(arrowStyle.fontSize!));
    expect(numberStyle.fontWeight, FontWeight.bold);

    final enemyName = tester.widget<RichText>(
      find.text(bt.enemyDisplayName(battle.enemies.first), findRichText: true),
    );
    enemyName.text.visitChildren((span) {
      if (span is TextSpan && (span.text?.isNotEmpty ?? false)) {
        expect(span.style?.fontSize, 16.0);
      }
      return true;
    });
    expect(tester.widget<Text>(find.text('1.')).style?.fontSize, 16.0);
  });
}
