import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/telekinesis.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/application/world_text.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/map_runtime.dart';
import 'package:lore2026_app/domain/map/telekinesis.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/domain/window/map_overview_window_data.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:shared_preferences/shared_preferences.dart';

Member _member(
  String name, {
  Family family = Family.fighter,
  int mp = 0,
  List<int>? skills,
}) {
  final member = Member(
    name: name,
    family: family,
    level: 5,
    abilities: List.filled(8, 10),
    skills: skills,
    mp: mp,
  );
  return member..hp = member.maxHp;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final session = HDGameSession();
  final host = HDFlutterUiHost();
  final windows = HDWindowManager();
  final settings = HDLanguageSettings();
  late LoreWorld world;

  Future<void> settle() => Future<void>.delayed(Duration.zero);
  HDSelectionWindow menu() => windows.windows.single as HDSelectionWindow;

  Future<void> press(LogicalKeyboardKey key) async {
    expect(game.processKey(key), isTrue);
    await settle();
  }

  Future<void> pick(int choice) async {
    menu().confirm(choice);
    await settle();
  }

  Future<void> expectResult() async {
    await settle();
    expect(host.isWaitingForKey, isFalse);
    expect(game.isScriptRunning, isFalse);
    expect(game.eventLogs, isNotEmpty);
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.loadResources();
    await settings.init();
  });

  setUp(() {
    world = LoreWorld.newGame(Episode.ep3, _member('주인공'));
    game.party.world = world;
    session.mapRuntime.clear();
    session.gameOption.mapType = HDTileProperties.TYPE_GROUND;
    session.setNewMap(MapModel()..init(20, 20));
    game.party.isMoving = false;
  });

  tearDown(() async {
    windows.clear();
    host.resetForTest();
    session.clearCurrentMap();
    await settings.select(HDLanguage.korean);
  });

  test('탐험 초능력 여섯 개의 이름과 비용 안내가 선택 언어를 따른다', () async {
    world.protagonist!.fieldEspSkill = 100;
    session.party.setPosition(4, 4);
    session.map!.getUnit(6, 4)!.ixObj0 = 100;
    expect(
      HDTelekinesis().register(HDTelekineticObject(
        id: 'practice',
        label: '연습 상자',
        weight: HDTelekinesisWeight.light,
        key: false,
        canPush: true,
        canPull: true,
        sprite: 100,
        start: (6, 4),
        min: (5, 4),
        max: (7, 4),
        finish: (7, 4),
        completedFlag: 'TEST_TK_DONE',
      )),
      isTrue,
    );

    await settings.select(HDLanguage.japanese);
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    final abilities = menu();
    abilities.moveCursor(1);
    const expected = {
      HDLanguage.japanese: [
        '超能力を選択 ===>',
        '超感覚  (HP-5) · 100歩',
        '透視  (HP-10) · 100歩',
        '予言  (HP0)',
        '読心  (HP-15) · 5歩',
        '千里眼  (HP-25) · 半径 14マス',
        '念動力  (HP-10) · 射程 4マス',
      ],
      HDLanguage.english: [
        'Choose an ESP ability ===>',
        'Extrasensory Perception  (HP-5) · 100 steps',
        'X-Ray Vision  (HP-10) · 100 steps',
        'Prophecy  (HP0)',
        'Mind Reading  (HP-15) · 5 steps',
        'Clairvoyance  (HP-25) · Radius: 14 tiles',
        'Telekinesis  (HP-10) · Range: 4 tiles',
      ],
      HDLanguage.simplifiedChinese: [
        '选择超能力 ===>',
        '超感知  (HP-5) · 100步',
        '透视  (HP-10) · 100步',
        '预言  (HP0)',
        '读心  (HP-15) · 5步',
        '千里眼  (HP-25) · 半径 14 格',
        '念动力  (HP-10) · 射程 4 格',
      ],
      HDLanguage.traditionalChinese: [
        '選擇超能力 ===>',
        '超感知  (HP-5) · 100步',
        '透視  (HP-10) · 100步',
        '預言  (HP0)',
        '讀心  (HP-15) · 5步',
        '千里眼  (HP-25) · 半徑 14 格',
        '念動力  (HP-10) · 射程 4 格',
      ],
    };
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      expect(menu(), same(abilities));
      expect(menu().selectedIndex, 2);
      expect(menu().choices, entry.value, reason: entry.key.id);
    }
    await press(LogicalKeyboardKey.escape);

    await settings.select(HDLanguage.japanese);
    await press(LogicalKeyboardKey.keyU);
    await pick(3);
    await pick(1);
    expect(menu().choices, expected[HDLanguage.japanese]);
    await pick(6);
    expect(menu().choices, ['念動力で操作する物体', '練習ボックス (7, 5) · 押す/引く ']);
    await pick(1);
    expect(menu().choices.skip(1).take(2).toList().map(settings.sourceText), [
      '押す',
      '引く',
    ]);
    await pick(1);
    expect(menu().choices.first, '練習ボックス：押す (HP-10)');
    await press(LogicalKeyboardKey.escape);
  });

  test('장비와 물품 이름을 슬롯 및 개수와 함께 번역한다', () async {
    world.give(ItemKey.hpPotion);
    const expected = {
      HDLanguage.english: ('Weapon - None', 'HP Potion'),
      HDLanguage.japanese: ('武器 - なし', '体力回復薬'),
      HDLanguage.simplifiedChinese: ('武器 - 无', '体力恢复药物'),
      HDLanguage.traditionalChinese: ('武器 - 無', '體力恢復藥物'),
    };
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      await press(LogicalKeyboardKey.keyW);
      await pick(1);
      expect(menu().choices[1], entry.value.$1);
      await press(LogicalKeyboardKey.escape);
      await press(LogicalKeyboardKey.keyU);
      await pick(4);
      expect(menu().choices[1], '${entry.value.$2}  x1');
      await press(LogicalKeyboardKey.escape);
    }
  });

  test('장착 및 해제 메뉴를 연 채로 언어를 바꿔도 장비 이름과 안내가 갱신된다', () async {
    const sword = 'weapon.long_sword';
    const dagger = 'weapon.dagger';
    world.protagonist!
      ..classId = ClassId.swordsman
      ..weapon = sword;
    world.give(dagger);
    const expected = {
      HDLanguage.english: (
        slot: 'Weapon',
        sword: 'Long Sword',
        unequip: 'Unequip',
        blocked: 'Dagger  x1  (Cannot equip)',
      ),
      HDLanguage.japanese: (
        slot: '武器',
        sword: '長剣',
        unequip: '外す',
        blocked: '短刀  x1  （装備不可）',
      ),
      HDLanguage.simplifiedChinese: (
        slot: '武器',
        sword: '长剑',
        unequip: '卸下',
        blocked: '匕首  x1  （无法装备）',
      ),
      HDLanguage.traditionalChinese: (
        slot: '武器',
        sword: '長劍',
        unequip: '卸下',
        blocked: '匕首  x1  （無法裝備）',
      ),
    };

    await press(LogicalKeyboardKey.keyW);
    await pick(1);
    final equipment = menu();
    expect(equipment.choices[1], '무기 - 장검');
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      expect(menu(), same(equipment));
      expect(equipment.choices[1], '${entry.value.slot} - ${entry.value.sword}');
    }

    await settings.select(HDLanguage.korean);
    await pick(1);
    final unequip = menu();
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      expect(menu(), same(unequip));
      expect(unequip.choices, [entry.value.sword, entry.value.unequip]);
    }

    await settings.select(HDLanguage.korean);
    await pick(1);
    await pick(1);
    final candidates = menu();
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      expect(menu(), same(candidates));
      expect(candidates.choices.skip(1), containsAll([
        '${entry.value.sword}  x1',
        entry.value.blocked,
      ]));
    }
    await press(LogicalKeyboardKey.escape);
    await press(LogicalKeyboardKey.escape);
  });

  test('C와 U는 같은 메뉴를 열고 방향키는 비활성 항목을 건너뛴다', () async {
    world
      ..join(
        _member('예언자', family: Family.mage, mp: 5, skills: [0, 0, 0, 0, 10, 0]),
      )
      ..give(CrystalKey.flame)
      ..give(CrystalKey.energy);

    for (final key in [LogicalKeyboardKey.keyC, LogicalKeyboardKey.keyU]) {
      await press(key);
      expect(menu().choices, [
        '능력이나 물건을 사용',
        '변화 마법',
        '치료 마법',
        '초능력',
        '크리스탈 사용',
      ]);
      expect(menu().selectedIndex, 3);
      await pick(2);
      expect(menu().selectedIndex, 3);
      await press(LogicalKeyboardKey.arrowUp);
      expect(menu().selectedIndex, 4);
      await press(LogicalKeyboardKey.arrowDown);
      expect(menu().selectedIndex, 3);
      await press(LogicalKeyboardKey.escape);
    }

    await press(LogicalKeyboardKey.keyE);
    expect(menu().choices, ['누가 초능력을 사용하겠습니까?', '주인공']);
    await pick(1);
    expect(menu().choices, ['사용할 초능력 ===>', '예언  (HP0)']);
    await press(LogicalKeyboardKey.escape);

    final target = world.protagonist!..hp = 1;
    await press(LogicalKeyboardKey.keyU);
    await pick(4);
    expect(menu().choices.skip(1), ['${itemName(CrystalKey.energy)}  x1']);
    await pick(1);
    expect(target.hp, target.maxHp);
    expect(world.countOf(CrystalKey.energy), 0);
    await expectResult();
  });

  test('E와 능력 메뉴에서 초감각과 투시는 별도 선택 후 바로 이동 가능하다', () async {
    final hero = world.protagonist!..fieldEspSkill = 30;
    final hp = hero.hp;
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    expect(menu().choices, [
      '사용할 초능력 ===>',
      '초감각  (HP-5) · 30걸음',
      '투시  (HP-10) · 30걸음',
      '예언  (HP0)',
    ]);
    await pick(2);
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
    expect(hero.hp, hp - 10);
    expect(world.buffs.clairvoyanceSteps, 30);
    expect(world.buffs.extrasensorySteps, 0);
    await press(LogicalKeyboardKey.keyU);
    await pick(3);
    await pick(1);
    await pick(1);
    expect(game.currentInputMode, HDInputMode.map);
    expect(hero.hp, hp - 15);
    expect(world.buffs.extrasensorySteps, 30);
    expect(world.buffs.clairvoyanceSteps, 30);
  });

  test('숙련도 20에는 초감각과 예언이 보이고 취소와 지역 제한은 비용을 차감하지 않는다', () async {
    final hero = world.protagonist!..fieldEspSkill = 20;
    final hp = hero.hp;
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    expect(menu().choices.skip(1), ['초감각  (HP-5) · 20걸음', '예언  (HP0)']);
    await press(LogicalKeyboardKey.escape);
    hero.fieldEspSkill = 30;
    session.mapRuntime.handicaps.add(HDHandicap.seeThrough);
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    expect(menu().choices.skip(1), ['예언  (HP0)']);
    await press(LogicalKeyboardKey.escape);
    expect(hero.hp, hp);
    expect(world.buffs.hasSightPower, isFalse);
  });

  test('염동력은 물체와 동작 선택, 미리보기 후 최종 시전에서만 비용을 차감한다', () async {
    final hero = world.protagonist!
      ..family = Family.mage
      ..classId = ClassId.esper
      ..fieldEspSkill = 50
      ..mp = 20;
    session.party.setPosition(4, 4);
    session.map!.getUnit(6, 4)!.ixObj0 = 100;
    final object = HDTelekineticObject(id: 'a', label: '상자',
      weight: HDTelekinesisWeight.light, key: false, canPush: true, canPull: true,
      sprite: 100, start: (6, 4), min: (5, 4), max: (7, 4), finish: (7, 4),
      completedFlag: 'TEST_TK_DONE');
    final telekinesis = HDTelekinesis();
    expect(telekinesis.register(object), isTrue);
    final hp = hero.hp;
    final mp = hero.mp;
    const cost = '(HP-5·MP-5)';

    Future<void> preview(int motionChoice) async {
      await press(LogicalKeyboardKey.keyE);
      await pick(1);
      await pick(menu().choices.indexOf('염동력  $cost · 사거리 4칸'));
      expect(telekinesis.preview!.selected, same(object));
      expect(menu().choices[1], contains('밀기/당기기'));
      await pick(1);
      expect(menu().choices, ['상자 조작', '밀기', '당기기', '취소']);
      await pick(motionChoice);
      expect(menu().choices.first, contains(cost));
      expect(hero.hp, hp);
      expect(hero.mp, mp);
      expect(object.position, (6, 4));
    }

    await preview(1);
    expect(telekinesis.preview!.chosen!.destination, (7, 4));
    await pick(2);
    expect(telekinesis.preview, isNull);
    expect(hero.hp, hp);
    expect(hero.mp, mp);
    await preview(2);
    expect(telekinesis.preview!.chosen!.destination, (5, 4));
    await pick(1);
    expect(telekinesis.preview, isNull);
    expect(object.position, (5, 4));
    expect(hero.hp, hp - 5);
    expect(hero.mp, mp - 5);
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
  });

  test('독심 숙련도 40에 실제 비용과 남은 걸음을 안내하고 취소하면 비용이 들지 않는다', () async {
    final hero = world.protagonist!..fieldEspSkill = 39;
    final hp = hero.hp;
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    expect(menu().choices.any((choice) => choice.startsWith('독심')), isFalse);
    await press(LogicalKeyboardKey.escape);
    hero.fieldEspSkill = 40;
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    expect(menu().choices, contains('독심  (HP-15) · 5걸음'));
    await press(LogicalKeyboardKey.escape);
    expect(hero.hp, hp);
    await press(LogicalKeyboardKey.keyE);
    await pick(1);
    await pick(menu().choices.indexOf('독심  (HP-15) · 5걸음'));
    expect(world.buffs.mindReadSteps, 5);
    expect(hero.hp, hp - 15);
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
  });

  test('현재 지역에서 쓸 수 있는 방법이 없으면 안내를 띄운다', () async {
    world.protagonist!.espPotentialOrigin = TraitOrigin.none;
    session.gameOption.mapType = HDTileProperties.TYPE_DEN;
    session.mapRuntime.handicaps.add(HDHandicap.teleport);
    world
      ..give(ItemKey.warpOrb)
      ..give(ItemKey.mpPotion)
      ..give(CrystalKey.flame)
      ..give(CrystalKey.ball);

    await press(LogicalKeyboardKey.keyU);
    await expectResult();
    expect(game.eventLogs.join(), '능력을 사용할 수 있는 사람이 없습니다.');
    expect(windows.windows, isEmpty);
  });

  test('주시자의 눈은 시전 즉시 이동할 수 있고 수정 구슬은 지도 창을 연다', () async {
    world
      ..join(
        _member(
          '변화 마법사',
          family: Family.mage,
          mp: 10,
          skills: [0, 20, 0, 0, 0, 0],
        ),
      )
      ..give(ItemKey.seeingOrb);

    await press(LogicalKeyboardKey.keyU);
    await pick(1); // 변화 마법
    await pick(1); // 변화 마법사
    await pick(menu().choices.indexOf('주시자의 눈'));
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
    expect(game.beholderEyeSteps, 5);
    expect(windows.windows, isEmpty);

    await press(LogicalKeyboardKey.keyU);
    await pick(4); // 물건 사용
    final overview = Completer<HDMapOverviewWindow>();
    void onWindowChanged() {
      final window = windows.windows.lastOrNull;
      if (window is HDMapOverviewWindow && !overview.isCompleted) {
        overview.complete(window);
      }
    }

    windows.addListener(onWindowChanged);
    try {
      await pick(1); // 수정 구슬
      final window = await overview.future.timeout(const Duration(seconds: 2));
      expect(game.currentInputMode, HDInputMode.window);
      expect(world.countOf(ItemKey.seeingOrb), 0);
      window.close();
    } finally {
      windows.removeListener(onWindowChanged);
    }
    await expectResult();
    expect(game.beholderEyeSteps, 5);
  });

  test('치료 가능한 시전자와 대상만 표시한다', () async {
    final healer = _member(
      '치료사',
      family: Family.mage,
      mp: 10,
      skills: [0, 0, 10, 0, 0, 0],
    );
    world
      ..join(healer)
      ..join(
        _member(
          '마력 부족',
          family: Family.mage,
          mp: 9,
          skills: [0, 0, 10, 0, 0, 0],
        ),
      )
      ..join(
        _member('기절', family: Family.mage, mp: 100, skills: [0, 0, 10, 0, 0, 0])
          ..unconscious = 1,
      );
    final target = world.protagonist!..hp = 1;

    await press(LogicalKeyboardKey.keyC);
    expect(menu().selectedIndex, 2);
    await pick(2);
    expect(menu().choices.skip(1), ['치료사']);
    await pick(1);
    expect(menu().choices.skip(1), [spellName('magic.heal_one')]);
    await pick(1);
    expect(menu().choices, ['누구에게?', '주인공']);
    await pick(1);
    expect(target.hp, greaterThan(1));
    expect(healer.mp, 0);
    await expectResult();
  });

  test('변화 마법은 지역 제한과 마력으로 주문을 거른다', () async {
    session.mapRuntime.handicaps.add(HDHandicap.eagleEye);
    final mage = _member(
      '마법사',
      family: Family.mage,
      mp: 5,
      skills: [0, 40, 0, 0, 0, 0],
    );
    world.join(mage);

    await press(LogicalKeyboardKey.keyC);
    await pick(1);
    expect(menu().choices.skip(1), ['마법사']);
    await pick(1);
    expect(menu().choices.skip(1), [
      spellName('magic.magic_torch'),
      spellName('magic.levitation'),
    ]);
    await pick(2);
    expect(world.hasBuff(FieldBuff.levitation), isTrue);
    expect(mage.mp, 0);
    await expectResult();
  });

  test('주 메뉴에서도 물건을 먼저 고르고 개인용 물건만 대상을 묻는다', () async {
    final mage = _member('마법사', family: Family.mage);
    world
      ..join(mage)
      ..give(ItemKey.mpPotion)
      ..give(ItemKey.bigTorch);

    await press(LogicalKeyboardKey.escape);
    await pick(menu().choices.indexOf('능력이나 물건을 사용'));
    await pick(4);
    expect(menu().choices, [
      '사용할 물건 ===>',
      '${itemName(ItemKey.mpPotion)}  x1',
      '${itemName(ItemKey.bigTorch)}  x1',
    ]);
    await pick(2);
    expect(windows.windows, isEmpty);
    expect(world.torch, LoreWorld.torchLimit);
    await expectResult();

    await press(LogicalKeyboardKey.keyU);
    await pick(4);
    await pick(1);
    expect(menu().choices, ['누구에게?', '마법사']);
    await pick(1);
    expect(mage.mp, mage.maxMp);
    expect(world.countOf(ItemKey.mpPotion), 0);
    await expectResult();
  });

  test('의식의 약초는 행동할 수 없는 대상에게도 쓸 수 있다', () async {
    final target = _member('기절한 동료')..unconscious = 1;
    world
      ..join(target)
      ..join(_member('죽은 동료')..dead = 1)
      ..give(ItemKey.awakeningHerb);

    await press(LogicalKeyboardKey.keyU);
    await pick(4);
    await pick(1);
    expect(menu().choices, ['누구에게?', '주인공', '기절한 동료']);
    await pick(2);
    expect(target.unconscious, 0);
    expect(world.countOf(ItemKey.awakeningHerb), 0);
    await expectResult();
  });
}
