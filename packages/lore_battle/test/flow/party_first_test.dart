import 'package:lore_battle/lore_battle.dart';
import 'package:test/test.dart';

import '../support/party.dart';

void main() {
  for (final action in [BattleAction.brace, BattleAction.autoBattle]) {
    test(
      'party alone acts in round one, fast enemy returns in round two ($action)',
      () {
        final setup = BattleSetup(
          party: [knight()],
          enemyKeys: const ['orc_soldier'],
          seed: 1,
          partyActsFirst: true,
          enemyOverrides: const {0: EnemyOverride(agility: 100, hp: 10000)},
        );
        final battle = Battle(BattleSetup.fromJson(setup.toJson()));
        battle.advance();
        battle.applyCommand(ChooseAction(0, action));
        final first = battle.advance();
        expect(
          first.first,
          action == BattleAction.brace ? isA<Braced>() : isA<AttackDeclared>(),
        );
        expect(battle.advance().single, isA<RoundStarted>());
        battle.applyCommand(const ChooseAction(0, BattleAction.brace));
        expect(battle.advance().first, isNot(isA<Braced>()));
      },
    );
  }
}
