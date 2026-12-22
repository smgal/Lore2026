import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:lore_battle/lore_battle.dart';

import 'item_names.dart';
import 'magic_names.dart';
import 'names.dart';
import 'noun.dart';

/// `BattleEvent` 를 사람이 읽는 한국어 줄로 바꾼다.
///
/// **문장과 조사는 전부 여기서 만든다.** `lore_battle` 은 행위자·대상·수치만
/// 넘기고(코드에 한국어 0 이 불변조건이다), 원작이 쓰던 문장은 이 파일이
/// 재현한다. 콘솔과 Flutter view 가 **같은 문장**을 쓴다.
///
/// 문장의 출처는 기획서 부록 E.7(원작 전투의 결과 문장과 색)과 제8·9장이다.
/// 띄어쓰기와 문장부호는 다듬었다 — 원작의 "빗나갔다 ...." · "얻었다 !" 를
/// "빗나갔다...." · "얻었다!" 로 쓴다.
///
/// 원작에 **없던 줄**은 앞에 [addedMarker] 를 붙인다. 두 종류다 — 원작이
/// 조용히 지나가던 것(독 피해, 분신 외의 상태 변화)과, 원작에 없던 위치
/// 규칙(사거리·대열·밀려남)이 만드는 줄.

/// 원작에 없던 줄임을 나타내는 표시.
const String addedMarker = '· ';

/// 줄 안에서 수치만 다른 색으로 낼 때 쓰는 표기 — `@D30@@`.
///
/// 원작이 하던 그대로다. 표기를 어떻게 그릴지는 읽는 쪽이 정한다.
String paintText(int colorIndex, Object text) {
  final code = colorIndex < 10
      ? String.fromCharCode(0x30 + colorIndex)
      : String.fromCharCode(0x41 + colorIndex - 10);
  return '@$code$text@@';
}

/// 줄 전체에 기본색을 입힌다. 안쪽 `@@` 까지 그 색으로 되돌린다.
///
/// 원작 파서에서 `@@` 는 **기본색 복귀**이지 바깥 색 복귀가 아니다. 그래서
/// 그냥 감싸면 수치 뒤가 기본색으로 떨어진다. 안쪽 `@@` 를 바깥 색 지정으로
/// 바꿔서 그것을 없앤다 — 색을 문자열로만 주고받는 쪽(앱의 로그)에 필요하다.
String withDefaultColor(String line, int colorIndex) {
  final code = paintText(colorIndex, '').substring(0, 2);
  return '$code${line.replaceAll('@@', code)}';
}

/// 일행이 준 피해의 수치. 줄은 회색인데 **수치만 흰색**이다(부록 E.7).
String highlightDealt(int amount) => paintText(TextColor.white, amount);

/// 일행이 받은 피해의 수치. 줄은 어두운 자주, **수치만 분홍**.
String highlightTaken(int amount) => paintText(TextColor.lightMagenta, amount);

/// 원작 16색 팔레트의 색 번호에 이름을 붙인 것. 그리는 방법은 읽는 쪽의
/// 일이라 여기에는 번호만 있다.
abstract final class TextColor {
  static const int black = 0;
  static const int blue = 1;
  static const int green = 2;
  static const int cyan = 3;
  static const int red = 4;
  static const int magenta = 5;
  static const int brown = 6;
  static const int lightGray = 7;
  static const int darkGray = 8;
  static const int lightBlue = 9;
  static const int lightGreen = 10;
  static const int lightCyan = 11;
  static const int lightRed = 12;
  static const int lightMagenta = 13;
  static const int yellow = 14;
  static const int white = 15;
}

/// 결과 줄에서 행위자를 가리키는 말 — "그"/"그녀", 모르면 이름.
String _he(BattleNames names, int slot) {
  final Object source = names;
  return source is BattleNarration
      ? source.pronoun(slot)
      : names.member(slot).text;
}

/// 무기 계통에 따른 동사 (부록 E.7).
String _strikeVerb(BattleNames names, int slot) {
  final Object source = names;
  if (source is! BattleNarration) return '공격했다';
  return switch (source.weaponKind(slot)) {
    WeaponKind.chop => '내려쳤다',
    WeaponKind.pierce => '찔렀다',
    WeaponKind.shoot => '쏘았다',
    WeaponKind.bare || WeaponKind.slash || WeaponKind.special => '공격했다',
  };
}

String _specialAttackName(EnemySpecial special) => switch (special) {
  EnemySpecial.poison => '독 공격',
  EnemySpecial.knockOut => '치명적 공격',
  EnemySpecial.slay => '죽음의 공격',
  EnemySpecial.none => '공격',
};

String _elementName(ElementKind element) => switch (element) {
  ElementKind.fire => '화염',
  ElementKind.ice => '냉기',
  ElementKind.lightning => '뇌전',
  ElementKind.force => '충격',
  ElementKind.mind => '정신',
  ElementKind.poison => '독',
  ElementKind.slash => '베기',
  ElementKind.pierce => '찌르기',
  ElementKind.blunt => '타격',
};

List<String> battleLines(BattleEvent event, BattleNames names) {
  switch (event) {
    // --- 판 ---------------------------------------------------------
    case EnemiesAppeared():
      return ['적이 출현했다 !!!'];

    case RoundStarted(:final round, :final enemyActsFirst):
      return [
        enemyActsFirst
            ? LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.d3a15d255c53508e",
                "{arg0}--- {arg1}번째 턴 (적이 먼저 움직인다) ---",
                {'arg0': addedMarker, 'arg1': round},
              )
            : LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.2e8b389f4ef0f988",
                "{arg0}--- {arg1}번째 턴 ---",
                {'arg0': addedMarker, 'arg1': round},
              ),
      ];

    case ActionSkipped(:final slot):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.0eb5c28e24ef7fb3",
          "{arg0}{arg1} 잠시 주저했다",
          {'arg0': p, 'arg1': p.sub1},
        ),
      ];

    case BattleEnded(:final code):
      return switch (code) {
        BattleResultCode.lose => ['일행은 모두 전투에서 패했다 !!'],
        // 도망 성공 줄은 `EscapeSucceeded` 가 이미 냈다.
        BattleResultCode.evade => const [],
        BattleResultCode.win => const [],
        BattleResultCode.none => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.11269bcc684e092f",
            "{arg0}[경고] 결과 없이 전투가 끝났다.",
            {'arg0': addedMarker},
          ),
        ],
      };

    // --- 일행의 무기 공격 ---------------------------------------------
    case AttackDeclared(:final slot, :final enemyIndex):
      final p = names.member(slot);
      final w = HDNoun(names.weapon(slot));
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          'battle.attack.declared',
          '{arg0}{arg1} {arg2}{arg3} {arg4}{arg5} {arg6}',
          {
            'arg0': p,
            'arg1': p.sub1,
            'arg2': w,
            'arg3': w.withJosa,
            'arg4': t,
            'arg5': t.obj,
            'arg6': _strikeVerb(names, slot),
          },
        ),
      ];

    case AttackMissed(:final slot):
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.7b8b11921fbbe293",
          "{arg0}의 공격은 빗나갔다....",
          {'arg0': _he(names, slot)},
        ),
      ];

    case NoWeaponTargetInReach(:final slot):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.417420b6b8d5b9ed",
          "사거리 안에 공격할 적이 없어 {arg0}{arg1} 공격하지 못했다.",
          {'arg0': p, 'arg1': p.sub1},
        ),
      ];

    case OutOfArrows():
      return ['화살이 다 떨어져 공격할 수 없었다'];

    case EnemyBlocked(
      :final slot,
      :final enemyIndex,
      :final kind,
      :final source,
    ):
      final he = _he(names, slot);
      if (source == DamageSource.spell) {
        final t = names.enemy(enemyIndex);
        return switch (kind) {
          BlockKind.resisted => [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.5c5a3101d6b28733",
              "{arg0}{arg1} {arg2}의 마법을 저지했다",
              {'arg0': t, 'arg1': t.sub1, 'arg2': he},
            ),
          ],
          BlockKind.absorbed => [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.d476c10a74e1aed9",
              "그러나, {arg0}{arg1} {arg2}의 마법 공격을 막았다",
              {'arg0': t, 'arg1': t.sub1, 'arg2': he},
            ),
          ],
        };
      }
      return switch (kind) {
        BlockKind.resisted => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.5bb9cbd04236abd8",
            "적은 {arg0}의 공격을 저지했다",
            {'arg0': he},
          ),
        ],
        BlockKind.absorbed => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.bcd5fa8fd186a1d5",
            "그러나, 적은 {arg0}의 공격을 막았다",
            {'arg0': he},
          ),
        ],
      };

    case EnemyDamaged(:final enemyIndex, :final amount, :final source):
      if (source == DamageSource.spell) {
        final t = names.enemy(enemyIndex);
        return [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.fab872bdf1b084ca",
            "{arg0}{arg1} {arg2}만큼의 피해를 입었다",
            {'arg0': t, 'arg1': t.sub1, 'arg2': highlightDealt(amount)},
          ),
        ];
      }
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.84b0bb1958d38060",
          "적은 {arg0}만큼의 피해를 입었다",
          {'arg0': highlightDealt(amount)},
        ),
      ];

    case EnemyCollapsed(:final slot, :final enemyIndex, :final source):
      final he = _he(names, slot);
      if (source == DamageSource.spell) {
        // 원작 표기가 무기 줄("의식불명")과 다르다 — 그대로 둔다.
        final t = names.enemy(enemyIndex);
        return [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.aabc29786732652c",
            "{arg0}{arg1} {arg2}의 마법에 의해 의식불능이 되었다",
            {'arg0': t, 'arg1': t.sub1, 'arg2': he},
          ),
        ];
      }
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.daf9f5f41ed43142",
          "적은 {arg0}의 공격으로 의식불명이 되었다",
          {'arg0': he},
        ),
      ];

    case EnemyFinished(
      :final slot,
      :final enemyIndex,
      :final source,
      :final flavour,
    ):
      final he = _he(names, slot);
      if (source == DamageSource.spell) {
        return [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.88c30b98d9f609ba",
            "{arg0}의 마법은 적을 완전히 제거해 버렸다",
            {'arg0': he},
          ),
        ];
      }
      final t = names.enemy(enemyIndex);
      // 원작에서 가장 강렬한 네 문장 (부록 E.7).
      return [
        switch (flavour % 4) {
          0 => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.d4a6f9564f636650",
            "{arg0}의 무기가 {arg1}의 심장을 꿰뚫었다",
            {'arg0': he, 'arg1': t},
          ),
          1 => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.35cce55cceb3db19",
            "{arg0}의 머리는 {arg1}의 공격으로 산산 조각이 났다",
            {'arg0': t, 'arg1': he},
          ),
          2 => '적의 피가 사방에 뿌려졌다',
          _ => '적은 비명과 함께 찢겨 나갔다',
        },
      ];

    case ExperienceForfeited(:final slot, :final amount):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.f73ebeb4d8d14449",
          "{arg0}의 정산 경험치에서 {arg1}만큼 빠졌다.",
          {'arg0': p, 'arg1': amount},
        ),
      ];

    case ExperienceGained(:final slot, :final amount):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.dabec559985859c3",
          "{arg0}{arg1} {arg2}만큼 경험치를 얻었다!",
          {
            'arg0': p,
            'arg1': p.sub1,
            'arg2': paintText(TextColor.lightCyan, amount),
          },
        ),
      ];

    // --- 위치 (원작에 없던 층) ----------------------------------------
    case AttackStrained(:final slot, :final enemyIndex, :final shortBy):
      final p = names.member(slot);
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.954af43495865e73",
          "{arg0}{arg1}{arg2} 사거리보다 {arg3}만큼 더 멀리 있는 {arg4}{arg5} 향해 몸을 뻗었다",
          {
            'arg0': addedMarker,
            'arg1': p,
            'arg2': p.sub1,
            'arg3': shortBy,
            'arg4': t,
            'arg5': t.obj,
          },
        ),
      ];

    case AttackIntercepted(
      :final slot,
      :final intendedIndex,
      :final actualIndex,
    ):
      final p = names.member(slot);
      final want = names.enemy(intendedIndex);
      final got = names.enemy(actualIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.d53454f23fdeea5c",
          "{arg0}앞을 막아선 {arg1}{arg2} {arg3}의 공격을 {arg4} 대신 받아냈다",
          {
            'arg0': addedMarker,
            'arg1': got,
            'arg2': got.sub2,
            'arg3': p,
            'arg4': want,
          },
        ),
      ];

    case FormationResolved(:final to):
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.4a847e075bde15bd",
          "일행이 한 걸음 전진했다. 가장 가까운 적과의 거리 {arg0}.",
          {'arg0': to + meleeDistance},
        ),
      ];
    case EnemyGroupAdvanced(:final enemyIndex, :final cells):
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.3e332b68bef6caba",
          "{arg0} 무리가 거리 {arg1}까지 접근했다.",
          {'arg0': names.enemy(enemyIndex), 'arg1': cells},
        ),
      ];

    case Charged(:final slot, :final toRank):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.7f0f48e3d5422e99",
          "{arg0}{arg1}{arg2} 앞으로 파고들었다! ({arg3}열)",
          {'arg0': addedMarker, 'arg1': p, 'arg2': p.sub2, 'arg3': toRank},
        ),
      ];

    case Braced(:final slot, :final toRank):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.0233fcc81fa84ef6",
          "{arg0}{arg1}{arg2} {arg3}열에서 자세를 낮추고 버틴다",
          {'arg0': addedMarker, 'arg1': p, 'arg2': p.sub2, 'arg3': toRank},
        ),
      ];

    case AttackerShovedBack(
      :final slot,
      :final enemyIndex,
      :final distanceCells,
    ):
      final p = names.member(slot);
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.04dd9e0165f485b1",
          "{arg0}{arg1}{arg2} 방패로 {arg3}{arg4} 거리 {arg5}까지 밀쳐냈다.",
          {
            'arg0': addedMarker,
            'arg1': p,
            'arg2': p.sub2,
            'arg3': t,
            'arg4': t.obj,
            'arg5': distanceCells,
          },
        ),
      ];

    case DodgedBack(:final slot, :final toRank):
      final p = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.c37f077c309e3b56",
          "{arg0}{arg1}{arg2} 몸을 던져 물러났다 — 아슬아슬하게 피했다. ({arg3}열)",
          {'arg0': addedMarker, 'arg1': p, 'arg2': p.sub2, 'arg3': toRank},
        ),
      ];

    case EnemyPushedBack(:final enemyIndex, :final toRank):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.8ad2ba2e0411c970",
          "{arg0}{arg1}{arg2} 뒤로 밀려났다. ({arg3}열)",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub2, 'arg3': toRank},
        ),
      ];

    case EnemyCornered(:final enemyIndex, :final extraDamage):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.291dc04d6eea0c7f",
          "{arg0}{arg1}{arg2} 더 물러설 곳이 없다! (+{arg3})",
          {
            'arg0': addedMarker,
            'arg1': t,
            'arg2': t.sub1,
            'arg3': highlightDealt(extraDamage),
          },
        ),
      ];

    case MemberPushedBack(:final slot, :final toRank):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.8ad2ba2e0411c970",
          "{arg0}{arg1}{arg2} 뒤로 밀려났다. ({arg3}열)",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub2, 'arg3': toRank},
        ),
      ];

    case MemberCornered(:final slot, :final extraDamage):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.291dc04d6eea0c7f",
          "{arg0}{arg1}{arg2} 더 물러설 곳이 없다! (+{arg3})",
          {
            'arg0': addedMarker,
            'arg1': t,
            'arg2': t.sub1,
            'arg3': highlightTaken(extraDamage),
          },
        ),
      ];

    case AffinityApplied(:final element, :final result):
      final name = _elementName(element);
      return [
        result == AffinityKind.weak
            ? LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.4998acd44cb09ac8",
                "{arg0}{arg1} 속성이 약점을 파고들었다!",
                {'arg0': addedMarker, 'arg1': name},
              )
            : LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.511f6dfe0b5efee2",
                "{arg0}{arg1} 속성은 잘 통하지 않았다.",
                {'arg0': addedMarker, 'arg1': name},
              ),
      ];

    // --- 일행의 마법 --------------------------------------------------
    case SpellCast(:final slot, :final magicId, :final enemyIndex):
      final p = names.member(slot);
      final m = HDNoun(magicName(magicId));
      switch (categoryOfSkill(magicId)) {
        case SkillCategory.attackOne:
        case SkillCategory.attackAll:
          final t = names.enemy(enemyIndex);
          return [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.45c335f7445a9680",
              "{arg0}{arg1} '{arg2}'{arg3} {arg4}에게 공격했다",
              {
                'arg0': p,
                'arg1': p.sub1,
                'arg2': m,
                'arg3': m.withJosa,
                'arg4': t,
              },
            ),
          ];
        case SkillCategory.special:
          final t = names.enemy(enemyIndex);
          return [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.8352ed2c046eff99",
              "{arg0}{arg1} {arg2}에게 {arg3}{arg4} 특수 공격을 했다",
              {
                'arg0': p,
                'arg1': p.sub1,
                'arg2': t,
                'arg3': m,
                'arg4': m.withJosa,
              },
            ),
          ];
        case SkillCategory.esp:
          if (enemyIndex < 0) {
            return [
              LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.63a0e4b75ac4ff5a",
                "{arg0}{arg1} 모든 적에게 {arg2}{arg3} 사용했다",
                {'arg0': p, 'arg1': p.sub1, 'arg2': m, 'arg3': m.obj},
              ),
            ];
          }
          final t = names.enemy(enemyIndex);
          return [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.ff2d3357dc6b69e3",
              "{arg0}{arg1} {arg2}에게 {arg3}{arg4} 사용했다",
              {'arg0': p, 'arg1': p.sub1, 'arg2': t, 'arg3': m, 'arg4': m.obj},
            ),
          ];
        case SkillCategory.summon:
          return [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.9210157a7dd3cdfe",
              "{arg0}{arg1} {arg2}{arg3} 시도했다",
              {'arg0': p, 'arg1': p.sub1, 'arg2': m, 'arg3': m.obj},
            ),
          ];
        case SkillCategory.cure:
        case null:
          // 원작의 치료는 명령을 고르는 자리에서 곧바로 결과만 나왔다.
          return [
            LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.0d99318c7b52a19f",
              "{arg0}{arg1}{arg2} {arg3}{arg4} 사용했다",
              {
                'arg0': addedMarker,
                'arg1': p,
                'arg2': p.sub1,
                'arg3': m,
                'arg4': m.obj,
              },
            ),
          ];
      }

    case NotEnoughSpellPoints():
      return ['마법 지수가 부족했다'];

    case SpellMissed(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.665f1f32461e635d",
          "그러나, {arg0}{arg1} 빗나갔다",
          {'arg0': t, 'arg1': t.obj},
        ),
      ];

    case DebuffApplied(:final enemyIndex, :final detail):
      final t = names.enemy(enemyIndex);
      return [
        switch (detail) {
          DebuffDetail.specialRemoved => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.2b880962ffe16e62",
            "{arg0}의 특수 공격 능력이 제거되었다",
            {'arg0': t},
          ),
          DebuffDetail.defenceLowered => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.1de1234ab4544640",
            "{arg0}의 방어 능력이 저하되었다",
            {'arg0': t},
          ),
          DebuffDetail.abilityLowered => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.1630097440af8705",
            "{arg0}의 전체적인 능력이 저하되었다",
            {'arg0': t},
          ),
          DebuffDetail.castingLowered => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.0e10126e958f9d69",
            "{arg0}의 마법 능력이 저하되었다",
            {'arg0': t},
          ),
          DebuffDetail.castingRemoved => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.da2402c984b4c3c7",
            "{arg0}의 마법 능력은 사라졌다",
            {'arg0': t},
          ),
          DebuffDetail.superhumanLowered => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.5d9975817213271b",
            "{arg0}의 초자연적 능력이 저하되었다",
            {'arg0': t},
          ),
          DebuffDetail.superhumanRemoved => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.db49426ca11d55a4",
            "{arg0}의 초자연적 능력은 사라졌다",
            {'arg0': t},
          ),
          DebuffDetail.poisoned => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.53f364e2bfbbbd14",
            "{arg0}{arg1} 중독 되었다",
            {'arg0': t, 'arg1': t.sub1},
          ),
        },
      ];

    case DebuffFailed(:final magicId, :final resisted):
      final m = magicName(magicId);
      return [
        resisted
            ? LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.6871c6cc0fd7c816",
                "{arg0} 공격은 저지 당했다",
                {'arg0': m},
              )
            : LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.79a70310f8350a78",
                "{arg0} 공격은 빗나갔다",
                {'arg0': m},
              ),
      ];

    // --- 치료와 물품 --------------------------------------------------
    //
    // 원작은 전투 중 치료의 실패 문장을 생략하고(9.4) 성공은 상태 패널의
    // 숫자로만 알렸다. 기록만 읽어도 알 수 있도록 줄을 넣었다.
    case MemberHealed(:final slot, :final amount):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.e389051bb44eb48d",
          "{arg0}{arg1}의 생명력이 {arg2} 회복되었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': amount},
        ),
      ];

    case MemberCured(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.e6fa4200471e5af0",
          "{arg0}{arg1}{arg2} 독에서 벗어났다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case MemberRevived(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.12ec86c628c13540",
          "{arg0}{arg1}{arg2} 의식을 되찾았다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case MemberResurrected(:final slot):
      // 부활은 **의식불명 상태로** 돌려놓는다 (9.4).
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.62b9a47ec3edd06d",
          "{arg0}{arg1}{arg2} 되살아났다. 아직 의식은 없다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case CureHadNoEffect():
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.73146b6fdafe791a",
          "{arg0}아무 일도 일어나지 않았다",
          {'arg0': addedMarker},
        ),
      ];

    case MemberMpRestored(:final slot, :final amount):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.2d607e4c1312d5b2",
          "{arg0}{arg1}의 마법 지수가 {arg2} 회복되었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': amount},
        ),
      ];

    case ItemUsed(:final slot, :final itemKey):
      final p = names.member(slot);
      final n = HDNoun(itemName(itemKey));
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.ef2ac47f038c4900",
          "{arg0}{arg1} {arg2}{arg3} 사용했다",
          {'arg0': p, 'arg1': p.sub1, 'arg2': n, 'arg3': n.obj},
        ),
      ];

    case CrystalDidNotReact(:final reason):
      return [
        switch (reason) {
          CrystalSilence.needsItsPair => '크리스탈은 전혀 반응하지 않았다.',
          CrystalSilence.wrongEnemy => '이 크리스탈은 선의 힘을 사용하는 적에게만 반응한다.',
        },
      ];

    case EnemyAged(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.acd572607f10b49c",
          "{arg0}{arg1} 순식간에 백여 년을 늙어 버렸다",
          {'arg0': t, 'arg1': t.sub1},
        ),
      ];

    case EnemySoulWithered():
      return ['적의 영혼은 크리스탈에 의해 저주를 받아 황폐화 되어졌다.'];

    case PartyRestored():
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.39a8f5daf40f14b6",
          "{arg0}크리스탈의 힘이 일행 모두를 일으켜 세웠다",
          {'arg0': addedMarker},
        ),
      ];

    // --- 초능력과 소환 -------------------------------------------------
    case FusionUnleashed(:final flavour):
      // 원작은 두 문장 가운데 하나를 무작위로 낸다(9.6: 우라늄 핵분열 /
      // 수소 핵융합). 문장 자체는 기획서에 없어 요지로 썼다.
      return [
        flavour == 0
            ? '땅속의 우라늄이 핵분열을 일으켜 고온의 열기가 적들을 감쌌다'
            : '공기 중의 수소가 핵융합을 일으켜 그 에너지를 적들에게 쏟아부었다',
      ];

    case EnemyRecruited():
      return ['적은 우리의 편이 되었다'];

    case MindControlFailed(:final reason):
      return [
        switch (reason) {
          MindControlFailure.immune => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.e040ac1ab8a4c50f",
            "{arg0}독심술은 전혀 통하지 않았다",
            {'arg0': addedMarker},
          ),
          MindControlFailure.outmatched => '아직 능력이 부족했다',
          MindControlFailure.unmoved => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.27b481cbc08334e6",
            "{arg0}적의 마음은 움직이지 않았다",
            {'arg0': addedMarker},
          ),
        },
      ];

    case EspHadNoEffect():
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.73146b6fdafe791a",
          "{arg0}아무 일도 일어나지 않았다",
          {'arg0': addedMarker},
        ),
      ];

    case EnemyWeakened(:final enemyIndex, :final stat):
      final t = names.enemy(enemyIndex);
      return [
        switch (stat) {
          WeakenedStat.resistance => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.5c170a43860f4801",
            "{arg0}{arg1}의 저항력이 떨어졌다",
            {'arg0': addedMarker, 'arg1': t},
          ),
          WeakenedStat.endurance => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.8cdc39bf5e23373a",
            "{arg0}{arg1}의 인내력이 떨어졌다",
            {'arg0': addedMarker, 'arg1': t},
          ),
          WeakenedStat.agility => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.bbfe74d1e5688050",
            "{arg0}{arg1}의 민첩성이 떨어졌다",
            {'arg0': addedMarker, 'arg1': t},
          ),
          WeakenedStat.accuracy => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.81dafe87dd9f2d0e",
            "{arg0}{arg1}의 정확성이 떨어졌다",
            {'arg0': addedMarker, 'arg1': t},
          ),
        },
      ];

    case EnemyTacticUsed(:final enemyIndex, :final tactic):
      final enemy = names.enemy(enemyIndex);
      return switch (tactic) {
        EnemyTactic.guard => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.4507ae06bd120f84",
            "{arg0}{arg1} 방어 태세를 취했다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
        EnemyTactic.retreat => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.51b2a0512b55132f",
            "{arg0}{arg1} 도망치려고 물러섰다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
        EnemyTactic.escaped => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.47fbac17c9c3e3e0",
            "{arg0}{arg1} 도망쳤다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
        EnemyTactic.escapeFailed => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.4d17cb707bfa3f49",
            "{arg0}{arg1} 도망치지 못했다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
        EnemyTactic.surrendered => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.edc238eaa22fc28c",
            "{arg0}{arg1} 항복했다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
        EnemyTactic.released => ['일행은 항복한 적을 놓아 주었다.'],
        EnemyTactic.killed => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.0bf6a8e65ef5d77a",
            "일행은 항복한 {arg0}{arg1} 죽였다.",
            {'arg0': enemy, 'arg1': enemy.obj},
          ),
        ],
        EnemyTactic.exhausted => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.e5ef55ddefbb3c3d",
            "{arg0}의 마력이 바닥났다.",
            {'arg0': enemy},
          ),
        ],
        EnemyTactic.recharged => [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.2ced2094caf848ae",
            "{arg0}{arg1} 다시 마력을 모았다.",
            {'arg0': enemy, 'arg1': enemy.sub1},
          ),
        ],
      };

    case EnemyFled(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.22858fcf0e1499da",
          "{arg0}{arg1} 겁을 먹고 도망가 버렸다",
          {'arg0': t, 'arg1': t.sub1},
        ),
      ];

    case EnemyPoisoned(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.53f364e2bfbbbd14",
          "{arg0}{arg1} 중독 되었다",
          {'arg0': t, 'arg1': t.sub1},
        ),
      ];

    case EnemyStruckDown(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.8ed8b8be03eca7ba",
          "{arg0}{arg1} 의식불명이 되었다",
          {'arg0': t, 'arg1': t.sub1},
        ),
      ];

    case AssistantJoined(:final source):
      // 설득은 "적은 우리의 편이 되었다" 가 이미 말했다.
      if (source == AssistantSource.persuasion ||
          source == AssistantSource.surrender) {
        return const [];
      }
      final a = names.member(assistantSeat);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.2a75532c1a304997",
          "{arg0}{arg1}{arg2} 나타나 일행의 곁에 섰다",
          {'arg0': addedMarker, 'arg1': a, 'arg2': a.sub2},
        ),
      ];

    case EscapeAttempted():
      return ['일행은 도망을 시도했다'];

    case EscapeFailed():
      return ['그러나, 일행은 성공하지 못했다'];

    case EscapeSucceeded():
      return ['성공적으로 도망을 갔다'];

    // --- 적의 차례 ----------------------------------------------------
    case EnemyPoisonTick(:final enemyIndex, :final amount):
      // 원작은 독 피해를 문장 없이 수치만 바꿨다 (부록 E.7).
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.6db2ff1999b79fa8",
          "{arg0}{arg1}{arg2} 독으로 {arg3}만큼의 피해를 입었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1, 'arg3': amount},
        ),
      ];

    case EnemyCollapsedFromPoison(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.ddf098a5583cc552",
          "{arg0}{arg1}{arg2} 독으로 의식불명이 되었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case EnemyDiedFromPoison(:final enemyIndex):
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.19997da4e531459f",
          "{arg0}{arg1}{arg2} 독으로 죽었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case EnemyAttackMissed(:final enemyIndex):
      final e = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.2b901ed2eae18133",
          "{arg0}{arg1} 빗맞추었다",
          {'arg0': e, 'arg1': e.sub1},
        ),
      ];

    case EnemyAttackStrained(:final enemyIndex, :final slot, :final shortBy):
      final e = names.enemy(enemyIndex);
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.954af43495865e73",
          "{arg0}{arg1}{arg2} 사거리보다 {arg3}만큼 더 멀리 있는 {arg4}{arg5} 향해 몸을 뻗었다",
          {
            'arg0': addedMarker,
            'arg1': e,
            'arg2': e.sub1,
            'arg3': shortBy,
            'arg4': t,
            'arg5': t.obj,
          },
        ),
      ];

    case EnemyAttackIntercepted(
      :final enemyIndex,
      :final intendedSlot,
      :final actualSlot,
    ):
      final e = names.enemy(enemyIndex);
      final want = names.member(intendedSlot);
      final got = names.member(actualSlot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.ea4b1ae0fcbf2a86",
          "{arg0}앞에 선 {arg1}{arg2} {arg3}의 공격을 {arg4} 대신 받아냈다",
          {
            'arg0': addedMarker,
            'arg1': got,
            'arg2': got.sub2,
            'arg3': e,
            'arg4': want,
          },
        ),
      ];

    case ShieldBlocked(:final enemyIndex, :final slot):
      final e = names.enemy(enemyIndex);
      final t = names.member(slot);
      // 두 줄의 색이 다르다 — 적이 움직인 줄은 분홍, 막아낸 줄은 회색.
      // 줄 하나에 색 하나라는 규칙을 지키려고 앞줄에만 표기를 박는다.
      return [
        paintText(
          TextColor.lightMagenta,
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.1aa36382d8c7741b",
            "{arg0}{arg1} {arg2}{arg3} 공격했다",
            {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': t.obj},
          ),
        ),
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.eafb3a83a4665286",
          "그러나, {arg0}{arg1} 방패로 적의 공격을 막았다",
          {'arg0': t, 'arg1': t.sub1},
        ),
      ];

    case MemberBlocked(
      :final enemyIndex,
      :final slot,
      :final kind,
      :final source,
    ):
      final e = names.enemy(enemyIndex);
      final t = names.member(slot);
      if (source == DamageSource.spell) {
        return [
          switch (kind) {
            BlockKind.resisted => LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.b5eeb2ef9be400a3",
              "그러나, {arg0}{arg1} 적의 마법을 저지했다",
              {'arg0': t, 'arg1': t.sub1},
            ),
            BlockKind.absorbed => LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.29555dfaa7a37ed8",
              "그러나, {arg0}{arg1} 적의 마법을 막아냈다",
              {'arg0': t, 'arg1': t.sub1},
            ),
          },
        ];
      }
      return [
        paintText(
          TextColor.lightMagenta,
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.1aa36382d8c7741b",
            "{arg0}{arg1} {arg2}{arg3} 공격했다",
            {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': t.obj},
          ),
        ),
        switch (kind) {
          BlockKind.resisted => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.0cc22111aa976ce7",
            "그러나, {arg0}{arg1} 적의 공격을 저지했다",
            {'arg0': t, 'arg1': t.sub1},
          ),
          BlockKind.absorbed => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.3195ad75691f4004",
            "그러나, {arg0}{arg1} 적의 공격을 방어했다",
            {'arg0': t, 'arg1': t.sub1},
          ),
        },
      ];

    case MemberDamaged(
      :final enemyIndex,
      :final slot,
      :final amount,
      :final source,
    ):
      final t = names.member(slot);
      final hurt = LoreMessages.text(
        "packages.lore_battle_text.lib.src.battle_lines.message.fab872bdf1b084ca",
        "{arg0}{arg1} {arg2}만큼의 피해를 입었다",
        {'arg0': t, 'arg1': t.sub1, 'arg2': highlightTaken(amount)},
      );
      if (source == DamageSource.spell) return [hurt];
      final e = names.enemy(enemyIndex);
      return [
        paintText(
          TextColor.lightMagenta,
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.3b8b88ab9c8b817d",
            "{arg0}{arg1} {arg2}에게 공격 받았다",
            {'arg0': t, 'arg1': t.sub1, 'arg2': e},
          ),
        ),
        hurt,
      ];

    case MemberCollapsed(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.ce1beecd4a39d7ee",
          "{arg0}{arg1}{arg2} 의식불명이 되었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case MemberDied(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.9ad2ad21bf1d48db",
          "{arg0}{arg1}{arg2} 죽었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case EnemyCastSpell(:final enemyIndex, :final spell, :final slot):
      final e = names.enemy(enemyIndex);
      final m = enemySpellName(spell);
      if (slot < 0) {
        return [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.c50020374730001c",
            "{arg0}{arg1} 일행 모두에게 '{arg2}'마법을 사용했다",
            {'arg0': e, 'arg1': e.sub1, 'arg2': m},
          ),
        ];
      }
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.725738f1c17d24ce",
          "{arg0}{arg1} {arg2}에게 '{arg3}'마법을 사용했다",
          {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': m},
        ),
      ];

    case EnemySpellMissed(:final enemyIndex):
      final e = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.4e48c8f08f9fc03b",
          "{arg0}의 마법공격은 빗나갔다",
          {'arg0': e},
        ),
      ];

    case EnemyHealedSelf(:final enemyIndex):
      final e = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.83c432a1760b22db",
          "{arg0}{arg1} 자신을 치료했다",
          {'arg0': e, 'arg1': e.sub1},
        ),
      ];

    case EnemyHealedAlly(:final enemyIndex, :final targetIndex):
    case EnemyRevivedAlly(:final enemyIndex, :final targetIndex):
      final e = names.enemy(enemyIndex);
      final t = names.enemy(targetIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.5e58c86c384630c1",
          "{arg0}{arg1} {arg2}{arg3} 치료했다",
          {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': t.obj},
        ),
      ];

    case EnemyAbilityUsed(:final enemyIndex, :final ability, :final slot):
      final e = names.enemy(enemyIndex);
      final what = _specialAttackName(ability);
      if (slot < 0) {
        return [
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.d024b937dbb9a5bd",
            "{arg0}{arg1} {arg2}을 시도했다",
            {'arg0': e, 'arg1': e.sub1, 'arg2': what},
          ),
        ];
      }
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.905b66d4f60119d6",
          "{arg0}{arg1} {arg2}에게 {arg3}을 시도했다",
          {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': what},
        ),
      ];

    case EnemyAbilityMissed(:final ability):
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.776c820a8bccfcbc",
          "{arg0}은 실패했다",
          {'arg0': _specialAttackName(ability)},
        ),
      ];

    case MemberEvadedAbility(:final slot, :final ability):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.1148c2e5c54f99ae",
          "그러나, {arg0}{arg1} {arg2}을 피했다",
          {'arg0': t, 'arg1': t.sub1, 'arg2': _specialAttackName(ability)},
        ),
      ];

    case MemberAfflicted(
      :final slot,
      :final ability,
      :final enemyIndex,
      :final mass,
    ):
      final t = names.member(slot);
      if (mass) {
        final e = names.enemy(enemyIndex);
        return [
          switch (ability) {
            EnemySpecial.poison => LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.d1865af14ed2f5bd",
              "{arg0}{arg1} {arg2}에 의해 독에 감염 되었다.",
              {'arg0': t, 'arg1': t.sub1, 'arg2': e},
            ),
            EnemySpecial.knockOut => LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.c01fdc9001a41801",
              "{arg0}{arg1} {arg2}에 의해 의식불명이 되었다.",
              {'arg0': t, 'arg1': t.sub1, 'arg2': e},
            ),
            EnemySpecial.slay || EnemySpecial.none => LoreMessages.text(
              "packages.lore_battle_text.lib.src.battle_lines.message.cc99f7920b7fc13c",
              "{arg0}{arg1} {arg2}에 의해 급사 당했다.",
              {'arg0': t, 'arg1': t.sub1, 'arg2': e},
            ),
          },
        ];
      }
      return [
        switch (ability) {
          EnemySpecial.poison => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.ec7eb6459f1f5beb",
            "{arg0}{arg1} 중독 되었다 !!",
            {'arg0': t, 'arg1': t.sub1},
          ),
          EnemySpecial.knockOut => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.2ab30e7f37fd938a",
            "{arg0}{arg1} 의식불명이 되었다 !!",
            {'arg0': t, 'arg1': t.sub1},
          ),
          EnemySpecial.slay || EnemySpecial.none => LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.f122d80df12dddcb",
            "{arg0}{arg1} 죽었다 !!",
            {'arg0': t, 'arg1': t.sub1},
          ),
        },
      ];

    case ArmourBreakAttempted(:final enemyIndex, :final slot, :final broken):
      final e = names.enemy(enemyIndex);
      final t = names.member(slot);
      return [
        paintText(
          TextColor.lightMagenta,
          LoreMessages.text(
            "packages.lore_battle_text.lib.src.battle_lines.message.e1449d3ac374131f",
            "{arg0}{arg1} {arg2}의 갑옷파괴를 시도했다",
            {'arg0': e, 'arg1': e.sub1, 'arg2': t},
          ),
        ),
        broken
            ? LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.e52be8a1373e0132",
                "{arg0}의 갑옷은 파괴되었다",
                {'arg0': t},
              )
            : LoreMessages.text(
                "packages.lore_battle_text.lib.src.battle_lines.message.071553aa5401572d",
                "그러나, {arg0}{arg1} 성공하지 못했다",
                {'arg0': e, 'arg1': e.sub1},
              ),
      ];

    case EnemySummoned(:final callerIndex, :final enemyIndex):
      final e = names.enemy(callerIndex);
      final t = names.enemy(enemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.36d17219723dd5b3",
          "{arg0}{arg1} {arg2}{arg3} 생성시켰다",
          {'arg0': e, 'arg1': e.sub1, 'arg2': t, 'arg3': t.obj},
        ),
      ];

    case MemberAbducted(:final enemyIndex, :final newEnemyIndex):
      // 넘어간 뒤이므로 이름은 적 목록에서 찾는다. 원작은 목적격을 틀리게
      // 썼다(부록 A #40) — 바로잡은 형태다.
      final e = names.enemy(enemyIndex);
      final a = names.enemy(newEnemyIndex);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.fb7af534b5ab13b7",
          "{arg0}{arg1} 독심술을 사용하여 {arg2}{arg3} 자기편으로 끌어들였다",
          {'arg0': e, 'arg1': e.sub1, 'arg2': a, 'arg3': a.obj},
        ),
      ];

    case EnemyClonesShifted():
      // 원작도 문장이 없다 — 적 목록만 다시 그려진다.
      return const [];

    case MemberPoisonTick(:final slot, :final amount):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.6db2ff1999b79fa8",
          "{arg0}{arg1}{arg2} 독으로 {arg3}만큼의 피해를 입었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1, 'arg3': amount},
        ),
      ];

    case MemberCollapsedFromPoison(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.ddf098a5583cc552",
          "{arg0}{arg1}{arg2} 독으로 의식불명이 되었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    case MemberDiedFromPoison(:final slot):
      final t = names.member(slot);
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.7c115f41a3a65fd3",
          "{arg0}{arg1}{arg2} 독을 이기지 못하고 죽었다",
          {'arg0': addedMarker, 'arg1': t, 'arg2': t.sub1},
        ),
      ];

    // --- 정산 ---------------------------------------------------------
    case GoldSettled(:final amount):
      return [
        LoreMessages.text(
          "packages.lore_battle_text.lib.src.battle_lines.message.8a01a9d9137a8c9f",
          "일행은 {arg0}개의 금을 얻었다.",
          {'arg0': amount},
        ),
      ];
  }
}

// --- 색 ------------------------------------------------------------

/// 한 이벤트가 만드는 줄의 색 — 부록 E.7 의 표다.
///
/// | 색 | 뜻 |
/// |---|---|
/// | 15 흰색 | 일행이 움직인 줄, 승리의 금화 |
/// | 7 회색 | 빗나감·저지·막힘, 적이 입은 피해(수치만 흰색) |
/// | 12 빨강 | 적을 쓰러뜨림·마무리 |
/// | 14 노랑 | 경험치 (수치만 하늘색) |
/// | 13 분홍 | 적이 움직인 줄, 조우, 패배 |
/// | 5 어두운 자주 | 대원이 입은 피해 (수치만 분홍) |
/// | 4 어두운 빨강 | 치명적인 결과 — 중독·의식불명·죽음 |
/// | 11 하늘색 | 도망 성공 |
///
/// 원작에 대응하는 줄이 없는 이벤트(위치 규칙, 조용히 지나가던 것들)는
/// 위 뜻을 따라 붙였고, 판정과 무관한 진행 표시만 8번이다.
int battleLineColor(BattleEvent event) => switch (event) {
  // 판
  EnemiesAppeared() => TextColor.lightMagenta,
  RoundStarted() => TextColor.darkGray,
  ActionSkipped() => TextColor.white,
  BattleEnded(:final code) => switch (code) {
    BattleResultCode.win => TextColor.white,
    BattleResultCode.evade => TextColor.lightCyan,
    BattleResultCode.lose => TextColor.lightMagenta,
    BattleResultCode.none => TextColor.lightRed,
  },

  // 일행이 움직인 줄
  AttackDeclared() => TextColor.white,
  SpellCast() => TextColor.white,
  ItemUsed() => TextColor.white,
  EscapeAttempted() => TextColor.white,
  Charged() => TextColor.white,
  Braced() => TextColor.white,

  // 빗나감·저지·막힘·실패
  AttackMissed() => TextColor.lightGray,
  OutOfArrows() || NoWeaponTargetInReach() => TextColor.lightGray,
  EnemyBlocked() => TextColor.lightGray,
  NotEnoughSpellPoints() => TextColor.lightGray,
  SpellMissed() => TextColor.lightGray,
  DebuffFailed() => TextColor.lightGray,
  CureHadNoEffect() => TextColor.lightGray,
  CrystalDidNotReact() => TextColor.lightGray,
  MindControlFailed() => TextColor.lightGray,
  EspHadNoEffect() => TextColor.lightGray,
  EscapeFailed() => TextColor.lightGray,
  EnemyAttackMissed() => TextColor.lightGray,
  EnemySpellMissed() => TextColor.lightGray,
  EnemyAbilityMissed() => TextColor.lightGray,
  MemberEvadedAbility() => TextColor.lightGray,
  // 앞줄만 분홍을 직접 박는다
  ShieldBlocked() => TextColor.lightGray,
  MemberBlocked() => TextColor.lightGray,
  ArmourBreakAttempted(:final broken) =>
    broken ? TextColor.magenta : TextColor.lightGray,
  // 사거리가 모자란 줄. 무효가 아니라 벌점이라 회색이다
  AttackStrained() => TextColor.lightGray,
  EnemyAttackStrained() => TextColor.lightGray,
  AffinityApplied(:final result) =>
    result == AffinityKind.weak ? TextColor.white : TextColor.lightGray,

  // 적이 입은 피해 — 수치만 흰색
  EnemyDamaged() => TextColor.lightGray,
  EnemySoulWithered() => TextColor.lightGray,
  EnemyPoisonTick() => TextColor.lightGray,
  EnemyCornered() => TextColor.lightGray,

  // 적을 쓰러뜨림
  EnemyCollapsed() => TextColor.lightRed,
  EnemyFinished() => TextColor.lightRed,
  EnemyStruckDown() => TextColor.lightRed,
  EnemyCollapsedFromPoison() => TextColor.lightRed,
  EnemyDiedFromPoison() => TextColor.lightRed,

  // 적이 약해짐
  DebuffApplied() => TextColor.lightRed,
  EnemyWeakened() => TextColor.lightRed,
  EnemyPoisoned() => TextColor.lightRed,
  EnemyAged() => TextColor.lightRed,
  EnemyPushedBack() => TextColor.lightCyan,
  AttackIntercepted() => TextColor.lightCyan,
  AttackerShovedBack() => TextColor.lightCyan,
  DodgedBack() => TextColor.lightCyan,

  // 경험치·금화
  ExperienceGained() || ExperienceForfeited() => TextColor.yellow,
  GoldSettled() => TextColor.white,

  // 치료
  MemberHealed() => TextColor.white,
  MemberCured() => TextColor.white,
  MemberRevived() => TextColor.white,
  MemberResurrected() => TextColor.white,
  MemberMpRestored() => TextColor.white,
  PartyRestored() => TextColor.white,

  // 크게 좋은 일
  EnemyRecruited() => TextColor.lightCyan,
  EnemyFled() || EnemyTacticUsed() => TextColor.lightGreen,
  EscapeSucceeded() => TextColor.lightCyan,
  AssistantJoined() => TextColor.lightCyan,
  FusionUnleashed() => TextColor.white,

  // 진형
  FormationResolved() || EnemyGroupAdvanced() => TextColor.yellow,

  // 적이 움직인 줄
  EnemyCastSpell() => TextColor.lightMagenta,
  EnemyHealedSelf() => TextColor.lightMagenta,
  EnemyHealedAlly() => TextColor.lightMagenta,
  EnemyRevivedAlly() => TextColor.lightMagenta,
  EnemyAbilityUsed() => TextColor.lightMagenta,
  EnemySummoned() => TextColor.lightMagenta,
  MemberAbducted() => TextColor.lightMagenta,
  EnemyAttackIntercepted() => TextColor.lightMagenta,
  EnemyClonesShifted() => TextColor.lightMagenta,

  // 대원이 입은 피해 — 수치만 분홍
  MemberDamaged() => TextColor.magenta,
  MemberPoisonTick() => TextColor.magenta,
  MemberPushedBack() => TextColor.magenta,
  MemberCornered() => TextColor.magenta,

  // 치명적인 결과
  MemberAfflicted(:final mass) => mass ? TextColor.lightMagenta : TextColor.red,
  MemberCollapsed() => TextColor.red,
  MemberDied() => TextColor.red,
  MemberCollapsedFromPoison() => TextColor.red,
  MemberDiedFromPoison() => TextColor.red,
};
