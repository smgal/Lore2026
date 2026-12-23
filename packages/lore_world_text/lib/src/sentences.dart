/// 명령의 결과를 문장으로 — 거절 하나에 한 문장, 사건 하나에 한두 문장.
///
/// 기획서가 문구를 정해 둔 곳은 그 문구를 쓴다(띄어쓰기·맞춤법은 고쳤다).
/// 정해 두지 않은 곳은 같은 말투로 지어 넣었고, 그런 문장은 주석에 「지음」
/// 이라고 적었다.
///
/// 이벤트는 자리 번호만 싣는다 — 이름은 [LoreWorld] 에서 찾는다.
library;

import 'message_resources.dart';
import 'package:lore_world/lore_world.dart';

import 'josa.dart';
import 'names.dart';

/// 글자 색 — 앱의 `@X…@@` 표기(원작 16색 번호, 16진수 한 글자).
const String _red = 'C'; // 밝은 빨강 — 경고 · 위험
const String _cyan = 'B'; // 하늘색 — 시스템 알림
const String _yellow = 'E'; // 노랑 — 중요한 결과

String _paint(String colour, String text) => '@$colour$text@@';

/// 자리 [seat] 의 이름. 비었으면 「누군가」.
String _who(LoreWorld world, int? seat) {
  if (seat == null) return '누군가';
  final m = world.seats.length > seat ? world.seats[seat] : null;
  if (m == null) return '누군가';
  return memberDisplayName(m, episode: world.episode);
}

String _whoWith(LoreWorld world, int? seat, String pair) =>
    josa(_who(world, seat), pair);

// ── 거절 ────────────────────────────────────────────────────────

/// 거절 하나를 한 문장으로. [world] 를 주면 사람 이름을 넣는다.
String refusalLine(Refusal r, {LoreWorld? world}) {
  String who(String pair) =>
      world == null ? '' : '${_whoWith(world, r.seat, pair)} ';
  final thing = r.key == null ? '그것' : nameOf(r.key!);

  return switch (r.reason) {
    RefusalReason.noSuchMember => '그 자리에는 아무도 없습니다.',
    RefusalReason.invalidSeat => '고를 수 없는 사람입니다.',
    RefusalReason.invalidAmount => '그 수는 고를 수 없습니다.',
    RefusalReason.unknownItem => '알 수 없는 물건입니다.',
    RefusalReason.emptyName => '이름을 입력하십시오.',
    RefusalReason.nameTooLong => '이름은 한글 4자 또는 영문 8자까지입니다.',
    RefusalReason.invalidGender => '성별을 고르십시오.',
    RefusalReason.invalidAnswers => '모든 질문에 답해 주십시오.',
    RefusalReason.invalidPointSplit => '남아 있는 지수를 모두 나눠 주십시오.',
    RefusalReason.invalidSkillSplit => '기술치의 합이 맞지 않습니다.',
    RefusalReason.classRequirementNotMet => '그 계급이 되기에는 기술치가 모자랍니다.',
    RefusalReason.classNotSelectable => '고를 수 없는 계급입니다.',
    RefusalReason.alreadyThatClass => '이미 그 계급입니다.',
    RefusalReason.notFighterFamily => '당신은 전투사 계열이 아닙니다.',
    RefusalReason.notMageFamily => '당신은 마법사 계열이 아닙니다.',
    RefusalReason.skillAtCap => '이 분야는 더 배울 것이 없습니다.',
    RefusalReason.skillNotForClass => '당신의 계급과 맞지 않습니다.',
    RefusalReason.notEnoughExp => '아직 경험치가 모자랍니다.',
    // 지음 — 제1부: 스피카를 만나기 전.
    RefusalReason.espTrainingLocked => '아직 초자연력을 가르쳐 줄 사람이 없습니다.',
    RefusalReason.notEnoughGoldForClassChange => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.c43321190468edb2",
      "그러나 일행에게는 직업을 바꿀 때 드는 비용인 금 {arg0}개가 없습니다.",
      {'arg0': classChangeFee},
    ),
    RefusalReason.notEnoughGold => '당신은 충분한 돈이 없습니다.',
    RefusalReason.atLimit => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.f3642e0ce3b1f11c",
      "{arg0}{arg1} 더 이상 가질 수 없습니다.",
      {'arg0': thing, 'arg1': particle(thing, '은/는')},
    ),
    RefusalReason.notForSale => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.51def7bb91360ee4",
      "{arg0}{arg1} 팔지 않습니다.",
      {'arg0': thing, 'arg1': particle(thing, '은/는')},
    ),
    RefusalReason.wrongShop => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.198b165f9ed8c187",
      "{arg0}{arg1} 여기서 팔지 않습니다.",
      {'arg0': thing, 'arg1': particle(thing, '은/는')},
    ),
    RefusalReason.notInBackpack => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.a5ac9f936616480d",
      "배낭에 {arg0}{arg1} 없습니다.",
      {'arg0': thing, 'arg1': particle(thing, '이/가')},
    ),
    RefusalReason.slotOccupied => '이미 장착한 것이 있습니다. 먼저 해제하십시오.',
    RefusalReason.classCannotUse => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.e04cb7c807124c9c",
      "{arg0}{arg1}{arg2} 쓸 수 없는 계급입니다.",
      {'arg0': who('은/는'), 'arg1': thing, 'arg2': particle(thing, '을/를')},
    ),
    RefusalReason.nothingEquipped => '장착한 것이 없습니다.',
    RefusalReason.backpackFull => '배낭이 가득 찼습니다.',
    RefusalReason.alreadyDead => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.98e5e2b3491770f6",
      "{arg0}이미 죽은 상태입니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.alreadyUnconscious => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.8e51834a2999c64b",
      "{arg0}이미 의식 불명입니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.poisonSpreading => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.c2c2c02c6cb3c515",
      "{arg0}독이 퍼진 상태입니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.noTreatmentNeeded => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.11f1f4789467dda4",
      "{arg0}치료할 필요가 없습니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.targetNotCurable => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.0df1cad497e6bb9c",
      "{arg0}치료될 상태가 아닙니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.notPoisoned => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.64390099802e6679",
      "{arg0}독에 걸리지 않았습니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.notUnconscious => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.183630a3d288b39d",
      "{arg0}의식 불명이 아닙니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.notDead => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.f6b4a50bb914c51b",
      "{arg0}아직 살아 있습니다.",
      {'arg0': who('은/는')},
    ),
    // 지음 — 죽음 수치 10000 이상.
    RefusalReason.beyondRevival => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.88c7087ff30f687e",
      "{arg0}너무 오래전에 죽어서 약초로는 되살릴 수 없습니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.noneOwned => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.a0656a2ff6e54351",
      "하지만 {arg0}{arg1} 없습니다.",
      {'arg0': thing, 'arg1': particle(thing, '이/가')},
    ),
    RefusalReason.userCannotAct => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.316fec161eba0065",
      "{arg0}물품을 사용할 수 있는 상태가 아닙니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.notMagicUser => '마법사 계열이 아닙니다.',
    RefusalReason.battleOnly =>
      r.key == 'esp.telekinesis'
          ? '염력은 전투에서만 사용됩니다.'
          : LoreMessages.text(
              "packages.lore_world_text.lib.src.sentences.message.d00515381037a96c",
              "{arg0}{arg1} 전투에서만 쓸 수 있습니다.",
              {'arg0': thing, 'arg1': particle(thing, '은/는')},
            ),
    RefusalReason.casterCannotAct => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.99ac854a764be73c",
      "{arg0}마법을 사용할 수 있는 상태가 아닙니다.",
      {'arg0': who('은/는')},
    ),
    RefusalReason.notMagicFamily => '마법을 사용할 수 없는 계열입니다.',
    RefusalReason.spellLocked => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.8337f63140ae26f9",
      "아직 {arg0}{arg1} 쓸 수 있는 능력이 되지 않습니다.",
      {'arg0': thing, 'arg1': particle(thing, '을/를')},
    ),
    RefusalReason.notEnoughVitality => '생명력을 1 이상 남겨야 초능력을 쓸 수 있습니다.',
    RefusalReason.notEnoughMp => '마법 지수가 충분하지 않습니다.',
    RefusalReason.espTooWeak => LoreMessages.text(
      "packages.lore_world_text.lib.src.sentences.message.254bd52d7241c37b",
      "{arg0}{arg1}{arg2} 시도해 보았지만 아직은 역부족이었다.",
      {'arg0': who('은/는'), 'arg1': thing, 'arg2': particle(thing, '을/를')},
    ),
    RefusalReason.partyFull => '벌써 사람이 모두 채워져 있습니다.',
    RefusalReason.cannotDismissProtagonist => '당신은 일행을 떠날 수 없습니다.',
    RefusalReason.waterBlocked => '물 위를 걸을 수 없습니다.',
    // 지음 — 공중 부상(추락 방지장) 활성 중 물 진입 시도.
    RefusalReason.waterBlockedWhileLevitating =>
      '공중 부상은 추락을 막을 뿐, 낙차가 없는 수면 위는 걸을 수 없습니다.',
  };
}

// ── 사건 ────────────────────────────────────────────────────────

/// 결과 하나를 문장들로. 거절이면 그 까닭 한 줄.
///
/// 같은 문장이 사람마다 되풀이되는 경우(식량이 바닥났다)는 한 번만 낸다.
List<String> outcomeLines(Outcome outcome, LoreWorld world) {
  final refusal = outcome.refusal;
  if (refusal != null) return [refusalLine(refusal, world: world)];
  final lines = <String>[];
  for (final e in outcome.events) {
    for (final line in eventLines(e, world)) {
      if (lines.isNotEmpty && lines.last == line) continue;
      lines.add(line);
    }
  }
  return lines;
}

/// 사건 하나의 문장들. 화면에 낼 것이 없는 사건(지도 작업 요청, 조우 시작,
/// 게임 오버 — 앱이 따로 다룬다)은 빈 목록.
List<String> eventLines(LoreEvent e, LoreWorld world) {
  String who(int seat) => _who(world, seat);
  String w(int seat, String pair) => _whoWith(world, seat, pair);

  return switch (e) {
    // ── 일행 ──
    MemberJoined(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.aa17dac3d5a0c3c5",
        "{arg0} 일행에 참가했다.",
        {'arg0': w(seat, '이/가')},
      ),
    ],
    AssistantSet() => [
      if (world.assistant != null)
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.0ef56b73d57ba74c",
          "{arg0} 보조 일원이 되었다.",
          {
            'arg0': josa(
              memberDisplayName(world.assistant!, episode: world.episode),
              '이/가',
            ),
          },
        ),
    ],
    MemberDismissed(:final name, :final nameKey) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.c7eb23d893a5a18e",
        "{arg0} 일행에서 제외되었습니다.",
        {
          'arg0': josa(
            name.isNotEmpty
                ? name
                : (nameKey == null ? '누군가' : nameOf(nameKey)),
            '이/가',
          ),
        },
      ),
    ],
    SeatsSwapped() => ['일행의 순서가 변경되었습니다.'],
    CompanionsHidden() => const [],

    // ── 성장 ──
    SkillTrained(:final seat, :final skill, :final value) => [
      if (world.member(seat) case final m?)
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.5fb681b7f636a76f",
          "{arg0}의 {arg1} {arg2}{arg3} 되었다.",
          {
            'arg0': who(seat),
            'arg1': josa(skillName(m, skill), '이/가'),
            'arg2': value,
            'arg3': particle('$value', '이/가'),
          },
        ),
    ],
    AllCoursesCompleted() => ['모든 과정을 수료했으므로 모든 경험치를 레벨로 바꾸겠습니다.'],
    ClassChanged(:final seat, :final to) => [
      if (world.member(seat) case final m?)
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.ab9020871d31d81e",
          "{arg0} 이제 {arg1} 계급이 되었다.",
          {'arg0': w(seat, '은/는'), 'arg1': classNameOf(m.family, to)},
        ),
    ],
    DemigodAcquired(:final seat) => [
      LoreMessages.text(
        'character.demigodAcquired',
        '{arg0} 반신반인이 되었다.',
        {'arg0': w(seat, '이/가')},
      ),
    ],
    ExpTrained(:final hours) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.d9f5fb5ef4ae02fb",
        "일행은 {arg0}시간 동안 훈련을 받게 되었다.",
        {'arg0': hours},
      ),
    ],
    ExpGained(:final seat, :final amount) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.3e34b803df34a676",
        "{arg0} {arg1}만큼 경험치를 얻었다!",
        {'arg0': w(seat, '은/는'), 'arg1': amount},
      ),
    ],
    GoldGained(:final amount) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.8a01a9d9137a8c9f",
        "일행은 {arg0}개의 금을 얻었다.",
        {'arg0': amount},
      ),
    ],
    LevelUp(:final seat, :final level) => [
      _paint(
        _yellow,
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.a17329f6dab3d293",
          "{arg0}의 레벨은 {arg1}입니다.",
          {'arg0': who(seat), 'arg1': level},
        ),
      ),
    ],
    AbilityRaised(:final seat, :final ability, :final value) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.5fb681b7f636a76f",
        "{arg0}의 {arg1} {arg2}{arg3} 되었다.",
        {
          'arg0': who(seat),
          'arg1': josa(abilityName(ability), '이/가'),
          'arg2': value,
          'arg3': particle('$value', '이/가'),
        },
      ),
    ],

    // ── 장비 · 상점 · 병원 ──
    Equipped(:final seat, :final key) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.8b2078397bcabc72",
        "{arg0} {arg1} 장착했다.",
        {'arg0': w(seat, '은/는'), 'arg1': nameWith(key, '을/를')},
      ),
    ],
    Unequipped(:final seat, :final key) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.9198451820fc8874",
        "{arg0} {arg1} 해제했다.",
        {'arg0': w(seat, '은/는'), 'arg1': nameWith(key, '을/를')},
      ),
    ],
    EquipmentDiscarded(:final seat, :final key) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.82308978aa1c87bd",
        "{arg0} {arg1} 버렸다.",
        {'arg0': w(seat, '은/는'), 'arg1': nameWith(key, '을/를')},
      ),
    ],
    WeaponBlessed(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.8e803d40fced9dda",
        "{arg0}의 무기에 신의 축복이 내렸다.",
        {'arg0': _who(world, seat)},
      ),
    ],
    Purchased() => ['매우 고맙습니다.'],
    HospitalTreated(:final seat, :final treatment) => [
      switch (treatment) {
        Treatment.wounds => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.13ade8107f380240",
          "{arg0} 모든 건강이 회복되었다.",
          {'arg0': w(seat, '은/는')},
        ),
        Treatment.poison => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.96f8392602100064",
          "{arg0}의 독이 제거되었습니다.",
          {'arg0': who(seat)},
        ),
        Treatment.consciousness => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.dd861148d8452b34",
          "{arg0} 의식을 차렸습니다.",
          {'arg0': w(seat, '은/는')},
        ),
        Treatment.revival => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.6fe69f993b12555a",
          "{arg0} 다시 살아났습니다.",
          {'arg0': w(seat, '은/는')},
        ),
      },
    ],

    // ── 물품 · 마법 ──
    ItemUsed(:final key, :final remaining, :final consumed) => [
      if (consumed)
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.a9560e7fa9313dbd",
          "{arg0} 이제 {arg1}개 남았습니다.",
          {'arg0': nameWith(key, '은/는'), 'arg1': remaining},
        ),
    ],
    SpellCast(:final key) => switch (key) {
      'magic.magic_torch' => ['일행은 마법의 횃불을 밝혔습니다.'],
      _ => const <String>[],
    },
    HpRestored(:final seat, :final full) => [
      full
          ? LoreMessages.text(
              "packages.lore_world_text.lib.src.sentences.message.13ade8107f380240",
              "{arg0} 모든 건강이 회복되었다.",
              {'arg0': w(seat, '은/는')},
            )
          : LoreMessages.text(
              "packages.lore_world_text.lib.src.sentences.message.7e20fdfff1efc74b",
              "{arg0} 치료되었다.",
              {'arg0': w(seat, '은/는')},
            ),
    ],
    MpRestored(:final seat, :final amount) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.8e041d94765e6bc4",
        "{arg0}의 마법 지수가 {arg1}만큼 회복되었다.",
        {'arg0': who(seat), 'arg1': amount},
      ),
    ],
    PoisonCured(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.f0b0a43de34869fd",
        "{arg0}의 독이 제거되었다.",
        {'arg0': who(seat)},
      ),
    ],
    Awakened(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.3211780a01f604bc",
        "{arg0} 의식을 되찾았다.",
        {'arg0': w(seat, '은/는')},
      ),
    ],
    Revived(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.f386f63319477205",
        "{arg0} 다시 살아났다.",
        {'arg0': w(seat, '은/는')},
      ),
    ],
    NoEffect(:final seat, :final reason) => [
      refusalLine(Refusal(reason, seat: seat), world: world),
    ],
    TorchChanged() => const [],
    BuffsGranted(:final buffs) => [
      for (final b in buffs)
        switch (b) {
          FieldBuff.levitation => '일행은 공중 부상 중입니다.',
          FieldBuff.waterWalk => '일행은 물 위를 걸을 수 있습니다.',
          FieldBuff.swampWalk => '일행은 늪 위를 걸을 수 있습니다.',
        },
    ],
    BuffsExpired() => const [],
    FoodCreated(:final added, :final total) => [
      '식량 제조 마법은 성공적으로 수행되었습니다.',
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.4f379b7c4fdeccdb",
        "{arg0}개의 식량이 증가됨",
        {'arg0': added},
      ),
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.d0ca5fb36615e9a4",
        "일행의 현재 식량은 {arg0}개입니다.",
        {'arg0': total},
      ),
    ],
    MindReadingStarted() => ['당신은 잠시 동안 다른 사람의 마음을 읽을 수 있다.'],
    // 지음 — 원작은 말없이 풀렸다. 진행 기록 창에만 낸다.
    MindReadingEnded() => ['독심의 효과가 사라졌다.'],
    MapActionNeeded() => const [],
    StoryCrystalUsed() => const [],

    // ── 휴식 ──
    RestMember(:final seat, :final result) => [
      switch (result) {
        RestResult.noFood => '일행은 식량이 바닥났다.',
        RestResult.dead => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.a1cf23cf7b1a2d92",
          "{arg0} 죽었다.",
          {'arg0': w(seat, '은/는')},
        ),
        RestResult.regainedConsciousness => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.bf49ba2ec47c3be0",
          "{arg0} 의식이 회복되었다.",
          {'arg0': w(seat, '은/는')},
        ),
        RestResult.stillUnconscious => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.d138b1d1429bff79",
          "{arg0} 여전히 의식 불명이다.",
          {'arg0': w(seat, '은/는')},
        ),
        RestResult.unconsciousAndPoisoned => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.15fd89176b70e320",
          "독 때문에 {arg0}의 의식은 회복되지 않았다.",
          {'arg0': who(seat)},
        ),
        RestResult.poisoned => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.662b3f8a2471b3dd",
          "독 때문에 {arg0}의 건강은 회복되지 않았다.",
          {'arg0': who(seat)},
        ),
        RestResult.fullyRecovered => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.13ade8107f380240",
          "{arg0} 모든 건강이 회복되었다.",
          {'arg0': w(seat, '은/는')},
        ),
        RestResult.healed => LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.7e20fdfff1efc74b",
          "{arg0} 치료되었다.",
          {'arg0': w(seat, '은/는')},
        ),
      },
    ],

    // ── 걸음 ──
    MemberHarmed(:final seat, :final amount, :final result, :final cause) => [
      // 필드의 독은 원작도 말없이 HP 만 깎았다 — 쓰러질 때만 말한다.
      if (cause != HarmCause.poison)
        LoreMessages.text(
          "packages.lore_world_text.lib.src.sentences.message.159003bfa8f1b494",
          "{arg0} {arg1}만큼의 피해를 입었다.",
          {'arg0': w(seat, '은/는'), 'arg1': amount},
        ),
      if (result == DamageResult.fellUnconscious)
        _paint(
          _red,
          LoreMessages.text(
            "packages.lore_world_text.lib.src.sentences.message.76b841acd4416bb6",
            "{arg0} 의식 불명이 되었다.",
            {'arg0': w(seat, '은/는')},
          ),
        ),
      if (result == DamageResult.died)
        _paint(
          _red,
          LoreMessages.text(
            "packages.lore_world_text.lib.src.sentences.message.a1cf23cf7b1a2d92",
            "{arg0} 죽었다.",
            {'arg0': w(seat, '은/는')},
          ),
        ),
    ],
    EnteredSwamp(:final protected) => [
      if (!protected) _paint(_red, '일행은 독이 있는 늪에 들어갔다!!!'),
    ],
    MemberPoisoned(:final seat) => [
      LoreMessages.text(
        "packages.lore_world_text.lib.src.sentences.message.7b0fb4eea479c8ac",
        "{arg0} 중독되었다.",
        {'arg0': w(seat, '은/는')},
      ),
    ],
    EnteredLava() => [_paint(_red, '일행은 용암 지대로 들어섰다!!!')],
    EncounterStarted() => const [],
    GameOver() => const [],
  };
}

/// 시스템 알림 한 줄 — 「[ 황금 + 4 ]」 같은 획득·변화 알림 (제13장 13.5).
String noticeLine(String text) => _paint(_cyan, '[ $text ]');
