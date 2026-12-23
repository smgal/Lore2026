import 'dart:io';
import 'dart:typed_data';

import 'package:bonfire/bonfire.dart' show BonfireGameInterface;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/map_runtime.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/panels/player_sprite.dart';
import 'package:lore_world/lore_world.dart';

Member _member(Family family, int classId, {String name = '주인공'}) => Member(
  name: name,
  family: family,
  classId: classId,
  abilities: const [10, 10, 10, 10, 10, 10, 10, 10],
);

class _MountedPlayer extends HDPlayerSprite {
  _MountedPlayer(super.party);

  @override
  bool get isMounted => true;
}

class _MapGame extends Fake implements BonfireGameInterface {
  _MapGame(this.player);

  @override
  final HDPlayerSprite player;
}

void main() {
  testWidgets('Backspace cycles 14 map appearances and Shift restores the hero', (
    tester,
  ) async {
    final game = HDGameMain();
    final session = HDGameSession();
    final runtime = session.mapRuntime;
    final host = HDFlutterUiHost();
    final previousGame = host.bonfireGame;
    final previousMap = session.map;
    final previousWorld = game.party.world;
    final previousEncounters = runtime.encounterEnabled;
    final previousTable = runtime.encounterTable.toList();
    addTearDown(() {
      host.attachBonfireGame(previousGame);
      session.map = previousMap;
      game.party.world = previousWorld;
      runtime.encounterEnabled = previousEncounters;
      runtime.encounterTable
        ..clear()
        ..addAll(previousTable);
    });

    final hero = _member(Family.mage, ClassId.archmage);
    game.party.world = LoreWorld.newGame(Episode.ep1, hero);
    session.map = MapModel()..init(1, 1);
    runtime.encounterEnabled = false;
    final player = _MountedPlayer(game.party);
    host.attachBonfireGame(_MapGame(player));
    expect(player.appearance, HDPlayerAppearance.archmage);

    for (final expected in const [
      HDPlayerAppearance.fighterUnarmed,
      HDPlayerAppearance.knightUnarmed,
      HDPlayerAppearance.swordsmanUnarmed,
      HDPlayerAppearance.hunterUnarmed,
      HDPlayerAppearance.monkUnarmed,
      HDPlayerAppearance.assassinUnarmed,
      HDPlayerAppearance.paladinUnarmed,
      HDPlayerAppearance.mage,
      HDPlayerAppearance.conjurer,
      HDPlayerAppearance.sorcerer,
      HDPlayerAppearance.wizard,
      HDPlayerAppearance.necromancer,
      HDPlayerAppearance.archmage,
      HDPlayerAppearance.timewalker,
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(player.appearance, expected);
    }

    runtime.encounterEnabled = true;
    runtime.encounterTable.add(18);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    expect(player.appearance, HDPlayerAppearance.fighterArmed);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(player.appearance, HDPlayerAppearance.archmage);
    expect(game.party.world.protagonist!.classId, ClassId.archmage);
  });

  group('resolvePlayerAppearance', () {
    test('전투사 계열 7직업은 직업별 비무장/무장 스프라이트를 고른다', () {
      const expected = <int, (HDPlayerAppearance, HDPlayerAppearance)>{
        ClassId.fighter: (
          HDPlayerAppearance.fighterUnarmed,
          HDPlayerAppearance.fighterArmed,
        ),
        ClassId.knight: (
          HDPlayerAppearance.knightUnarmed,
          HDPlayerAppearance.knightArmed,
        ),
        ClassId.swordsman: (
          HDPlayerAppearance.swordsmanUnarmed,
          HDPlayerAppearance.swordsmanArmed,
        ),
        ClassId.hunter: (
          HDPlayerAppearance.hunterUnarmed,
          HDPlayerAppearance.hunterArmed,
        ),
        ClassId.monk: (
          HDPlayerAppearance.monkUnarmed,
          HDPlayerAppearance.monkArmed,
        ),
        ClassId.assassin: (
          HDPlayerAppearance.assassinUnarmed,
          HDPlayerAppearance.assassinArmed,
        ),
        ClassId.paladin: (
          HDPlayerAppearance.paladinUnarmed,
          HDPlayerAppearance.paladinArmed,
        ),
      };

      final fighterDefs = classTable.where((c) => c.family == Family.fighter);
      expect(fighterDefs.length, expected.length);

      for (final def in fighterDefs) {
        final (unarmed, armed) = expected[def.id]!;
        final hero = _member(def.family, def.id);
        expect(
          resolvePlayerAppearance(leader: hero, hasEncounters: false),
          unarmed,
          reason: '${def.key} without encounters',
        );
        expect(
          resolvePlayerAppearance(leader: hero, hasEncounters: true),
          armed,
          reason: '${def.key} with encounters',
        );
      }
    });

    test('마법사 계열은 에스퍼를 제외하고 장소와 무관하게 직업별 마법사 모습을 쓴다', () {
      const expected = <int, HDPlayerAppearance>{
        ClassId.mage: HDPlayerAppearance.mage,
        ClassId.conjurer: HDPlayerAppearance.conjurer,
        ClassId.sorcerer: HDPlayerAppearance.sorcerer,
        ClassId.wizard: HDPlayerAppearance.wizard,
        ClassId.necromancer: HDPlayerAppearance.necromancer,
        ClassId.archmage: HDPlayerAppearance.archmage,
        ClassId.timewalker: HDPlayerAppearance.timewalker,
      };

      final mageDefs = classTable.where(
        (c) => c.family == Family.mage && c.id != ClassId.esper,
      );
      expect(mageDefs.length, expected.length);

      for (final def in mageDefs) {
        final appearance = expected[def.id]!;
        final hero = _member(def.family, def.id);
        expect(
          resolvePlayerAppearance(leader: hero, hasEncounters: false),
          appearance,
          reason: '${def.key} without encounters',
        );
        expect(
          resolvePlayerAppearance(leader: hero, hasEncounters: true),
          appearance,
          reason: '${def.key} with encounters',
        );
      }
    });

    test('반신반인 특성은 직업을 보존하며 전용 외형을 사용한다', () {
      final knight = _member(Family.fighter, ClassId.knight)
        ..demigodOrigin = TraitOrigin.acquired;
      final esper = _member(Family.mage, ClassId.esper)
        ..demigodOrigin = TraitOrigin.innate;
      expect(resolvePlayerAppearance(leader: knight, hasEncounters: false),
          HDPlayerAppearance.demigodFighterUnarmed);
      expect(resolvePlayerAppearance(leader: knight, hasEncounters: true),
          HDPlayerAppearance.demigodFighterArmed);
      expect(resolvePlayerAppearance(leader: esper, hasEncounters: false),
          HDPlayerAppearance.demigodMage);
      expect(knight.classId, ClassId.knight);
      expect(esper.classId, ClassId.esper);
    });

    test('제1부 에스퍼는 마법사가 아닌 전용 인간 모습으로 조우 여부에 따라 전환된다', () {
      final esper = _member(Family.mage, ClassId.esper);
      expect(
        resolvePlayerAppearance(leader: esper, hasEncounters: false),
        HDPlayerAppearance.esperUnarmed,
      );
      expect(
        resolvePlayerAppearance(leader: esper, hasEncounters: true),
        HDPlayerAppearance.esperArmed,
      );
    });

    test('일행 순서상 1번(가장 앞 자리) 인물의 직업을 기준으로 외형을 정한다', () {
      final world = LoreWorld.newGame(
        Episode.ep3,
        _member(Family.fighter, ClassId.knight, name: '1번 기사'),
      );
      world.join(_member(Family.mage, ClassId.archmage, name: '2번 대마법사'));

      expect(partySpriteLeader(world)?.name, '1번 기사');
      expect(
        resolvePlayerAppearance(
          leader: partySpriteLeader(world),
          hasEncounters: true,
        ),
        HDPlayerAppearance.knightArmed,
      );

      // 1번이 숨겨졌을 때는 남은 일행 중 가장 앞 사람을 따른다.
      world.seats[Seat.protagonist]!.hidden = true;
      expect(partySpriteLeader(world)?.name, '2번 대마법사');
      expect(
        resolvePlayerAppearance(
          leader: partySpriteLeader(world),
          hasEncounters: false,
        ),
        HDPlayerAppearance.archmage,
      );
    });

    test('일행이 비었을 때도 투사 기본 외형으로 안전하게 폴백한다', () {
      final emptyWorld = LoreWorld(episode: Episode.ep3);
      expect(partySpriteLeader(emptyWorld), isNull);
      expect(
        resolvePlayerAppearance(leader: null, hasEncounters: false),
        HDPlayerAppearance.fighterUnarmed,
      );
      expect(
        resolvePlayerAppearance(leader: null, hasEncounters: true),
        HDPlayerAppearance.fighterArmed,
      );
    });

    test('스프라이트 시트 파일 크기가 HDPlayerAppearance 전체 줄 수(26줄×4방향)와 일치한다', () {
      final rows = HDPlayerAppearance.values.map((a) => a.sheetRow).toList();
      expect(rows, List<int>.generate(HDPlayerAppearance.values.length, (i) => i));

      final bytes = File(
        'assets/images/${HDConfig.playerClassSpriteSheet}',
      ).readAsBytesSync();
      // PNG IHDR width (bytes 16..20) and height (bytes 20..24)
      final header = ByteData.sublistView(bytes, 16, 24);
      final width = header.getUint32(0);
      final height = header.getUint32(4);
      expect(width, 4 * 24);
      expect(height, HDPlayerAppearance.values.length * 24);
    });

    test('HDMapRuntime 조우 토글에 따라 무장 상태가 바뀌며 개발자 noEncounters에는 영향받지 않는다', () {
      final hero = _member(Family.fighter, ClassId.hunter);
      final runtime = HDMapRuntime();
      final dev = HDDevMode();
      final prevNoEnc = dev.noEncounters;
      addTearDown(() => dev.noEncounters = prevNoEnc);

      runtime.encounterEnabled = true;
      expect(
        resolvePlayerAppearance(
          leader: hero,
          hasEncounters: runtime.hasEncounters,
        ),
        HDPlayerAppearance.hunterUnarmed,
      );

      runtime.encounterTable.addAll([18, 19, 20]);
      expect(
        resolvePlayerAppearance(
          leader: hero,
          hasEncounters: runtime.hasEncounters,
        ),
        HDPlayerAppearance.hunterArmed,
      );

      dev.noEncounters = true;
      expect(
        resolvePlayerAppearance(
          leader: hero,
          hasEncounters: runtime.hasEncounters,
        ),
        HDPlayerAppearance.hunterArmed,
      );

      runtime.encounterEnabled = false;
      expect(
        resolvePlayerAppearance(
          leader: hero,
          hasEncounters: runtime.hasEncounters,
        ),
        HDPlayerAppearance.hunterUnarmed,
      );
    });
  });
}
