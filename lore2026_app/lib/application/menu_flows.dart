import 'dart:async';

import 'package:lore_world/lore_world.dart';

import 'field_magic.dart';
import 'field_rules.dart';
import 'game_reload_exception.dart';
import 'game_session.dart';
import 'language_menu.dart';
import 'language_settings.dart';
import 'ports/host_binding.dart';
import 'ports/ui_host.dart';
import 'save_manager.dart';
import 'scripting/script_engine_adapter.dart';
import 'tile_event_dispatcher.dart';
import 'telekinesis.dart';
import '../domain/map/telekinesis.dart';
import 'title_flow.dart';
import 'world_text.dart';

/// 주 메뉴와 그 아래 화면들 (제13장 13.3 · 13.4, 제11장 11.6 · 11.9).
///
/// ```
/// 당신의 명령을 고르시오 ===>
///   일행의 상태를 본다          개인의 상태와 장비
///   능력이나 물건을 사용        여기서 쉰다
///   게임 선택 상황
/// ```
///
/// 규칙은 전부 `LoreWorld` 의 명령이 정한다. 여기는 묻고, 넘기고, 돌아온
/// 결과를 말로 옮긴다 (`worldLines`).
class HDMenuFlows {
  static final HDMenuFlows _instance = HDMenuFlows._internal();
  factory HDMenuFlows() => _instance;
  HDMenuFlows._internal();

  UiHost get _game => HDHosts().ui;
  HDGameSession get _session => HDGameSession();
  LoreWorld get _world => _session.party.world;

  void _changed() {
    _session.party.notifyListeners();
    _game.refresh();
  }

  Future<void> _report(Outcome outcome) async {
    for (final line in worldLines(outcome)) {
      await _game.addLog(line, kind: ConsoleLine.result);
    }
    _changed();
  }

  /// 「한 명을 고르시오」. [seats] 중에서 고른다. 취소하면 null.
  Future<int?> _pickSeat(String prompt, List<int> seats) async {
    if (seats.isEmpty) return null;
    final picked = await _game.showWindowMenu([
      prompt,
      for (final s in seats) partyMemberName(s),
    ]);
    return picked <= 0 ? null : seats[picked - 1];
  }

  List<int> get _commandSeats => [
    for (final s in _world.presentSeats)
      if (s != Seat.assistant) s,
  ];

  // ───────────────────────────────────────────────────── 주 메뉴

  /// 필드에서 메뉴 흐름 하나를 단독으로 실행한다.
  ///
  /// 이동 중·스크립트 실행 중·맵 없음 상태에서는 열지 않으며, 실행 동안
  /// 대화창 오버레이(`beginNarrative`)와 타일 사건 배타 잠금(`runExclusive`)을
  /// 잡아 걷기·중복 호출을 막는다.
  ///
  /// [body] 가 `true` 를 돌려주면(예: 일행의 상황 보기) 키 입력을 기다리지 않고
  /// 출력된 콘솔 내용을 다음 출력 전까지 화면에 그대로 유지한다.
  Future<void> _runMenuFlow(Future<bool> Function() body) async {
    // An in-flight step must dispatch its landing tile before a menu can run.
    if (_session.map == null || _session.party.isMoving) return;
    if (HDTileEventDispatcher().isScriptRunning) return;

    _game.beginNarrative();
    final engine = HDScriptEngine();
    final navigationBefore = engine.navigationRequests;
    var navigated = false;
    var keepLogs = false;
    try {
      // 메뉴가 도는 동안은 걷기와 타일 사건을 받지 않는다.
      await HDTileEventDispatcher().runExclusive(() async {
        keepLogs = await body();
        // 메뉴에서 한 일이 일행을 쓰러뜨렸을 수 있다 (없는 일이지만
        // 규칙이 바뀌어도 여기서 잡힌다).
        await HDFieldRules().checkGameOver();
      });
      navigated = engine.navigationRequests != navigationBefore;
    } on GameReloadException {
      // 불러왔거나 제목 화면으로 돌아갔다 — 메뉴를 접는다.
      navigated = true;
    } finally {
      final keep = keepLogs && !navigated;
      await _game.endNarrative(autoFlush: !navigated && !keep, keepLogs: keep);
    }
  }

  Future<void> showMainMenu() => _runMenuFlow(() async {
    final choices = [
      "당신의 명령을 고르시오 ===>",
      "일행의 상태를 본다",
      "개인의 상태와 장비",
      "능력이나 물건을 사용",
      "여기서 쉰다",
      "게임 선택 상황",
      HDLanguageSettings().menuLabel,
    ];
    final selected = await _game.showWindowMenu(choices, x: 200, y: 60);
    switch (selected) {
      case 1:
        return await _showPartySubmenu();
      case 2:
        return await _showCharacterSubmenu();
      case 3:
        await _showAbilityMenu();
      case 4:
        await restHere();
      case 5:
        return await selectGameOption();
      case 6:
        await showLanguageMenu(_game);
    }
    return false;
  });

  Future<bool> _showPartySubmenu() async {
    final showingItems =
        _game.infoPaneMode == HDInfoPaneMode.inventory &&
        _game.inventoryTab == HDInventoryTab.items;
    final showingHealth = _game.statusPaneMode == HDStatusPaneMode.health;
    final seats = _world.presentSeats;
    final sortable = seats.where(Seat.isCompanion).toList();
    final dismissible = seats
        .where((seat) => seat != Seat.protagonist)
        .toList();
    final choices = [
      "일행의 상태를 본다",
      "일행의 상황을 본다",
      showingItems ? "크리스탈을 확인" : "일행이 가진 물품을 확인",
      showingHealth ? "일행의 기본 상태표로 돌아간다" : "일행의 건강 상태를 본다",
      if (sortable.length >= 2) "일행의 순서를 정렬",
      if (dismissible.length >= 2) "일행에서 제외 시킴",
    ];
    final selected = await _game.showWindowMenu(choices, x: 200, y: 60);
    switch (selected) {
      case 1:
        await showPartyStatus();
        return true;
      case 2:
        await showInventory();
        return true;
      case 3:
        await showHealthStatus();
        return true;
      case 4 when sortable.length >= 2:
        await _sortParty(sortable);
      case 4 || 5 when dismissible.length >= 2:
        await _dismissPartyMember(dismissible);
    }
    return false;
  }

  Future<bool> _showCharacterSubmenu() async {
    final selected = await _game.showWindowMenu(
      ["개인의 상태와 장비", "개인의 상황을 본다", "무기 장착 및 해제"],
      x: 200,
      y: 60,
    );
    switch (selected) {
      case 1:
        await showCharacterStatus();
        return true;
      case 2:
        await showEquipment();
    }
    return false;
  }

  /// 필드 단축키용 바로가기 — 주 메뉴를 거치지 않고 해당 흐름을 연다.
  Future<void> openAbilityMenu() => _runMenuFlow(() async {
    await _showAbilityMenu();
    return false;
  });
  Future<void> openEspMenu() => _runMenuFlow(() async {
    final seats = _eligibleCasters(_usableEsp);
    if (seats.isEmpty) {
      await _game.addLog("초능력을 사용할 수 있는 사람이 없습니다.", kind: ConsoleLine.result);
    } else {
      await _useEsp(seats);
    }
    return false;
  });
  Future<void> openEquipmentMenu() => _runMenuFlow(() async {
    await showEquipment();
    return false;
  });
  Future<void> openRestMenu() => _runMenuFlow(() async {
    await restHere();
    return false;
  });
  Future<void> openGameOptionMenu() => _runMenuFlow(selectGameOption);

  // ───────────────────────────────────────────────── 정보 화면

  /// 하단 두 패널을 기본 화면(좌하단 「일행의 상황」 · 우하단 기본 상태표)으로 복귀한다.
  Future<void> showPartyStatus() async {
    _game.showInfoPane(HDInfoPaneMode.partyStatus);
    _game.showStatusPane(HDStatusPaneMode.overview);
  }

  /// 좌하단 컨텍스트 뷰를 선택한 인물의 「개인의 상황」으로 전환한다.
  ///
  /// 우상단 대화 콘솔을 덮거나 키 입력을 기다리지 않고, 좌하단(288×160)
  /// 전체에 능력치·기술치·장비를 1페이지로 압축 표시한다.
  Future<void> showCharacterStatus() async {
    final seat = await _pickSeat("능력을 보고 싶은 인물을 선택하시오", _world.presentSeats);
    if (seat == null) return;
    _game.showInfoPane(HDInfoPaneMode.characterStatus, seat: seat);
  }

  /// 좌하단 컨텍스트 뷰를 「가진 물품」(소모품 10종 ↔ 크리스탈 9종)으로 전환한다.
  ///
  /// 이미 물품 탭이 열려 있으면 크리스탈 탭으로, 그렇지 않으면 물품 탭으로 연다.
  Future<void> showInventory() async {
    final nextTab =
        _game.infoPaneMode == HDInfoPaneMode.inventory &&
            _game.inventoryTab == HDInventoryTab.items
        ? HDInventoryTab.crystals
        : HDInventoryTab.items;
    _game.showInfoPane(HDInfoPaneMode.inventory, inventoryTab: nextTab);
  }

  /// 우하단 상태표를 기본 상태표 ↔ 건강 상태표(중독·기절·죽음)로 전환한다.
  Future<void> showHealthStatus() async {
    _game.showStatusPane(
      _game.statusPaneMode == HDStatusPaneMode.health
          ? HDStatusPaneMode.overview
          : HDStatusPaneMode.health,
    );
  }

  Future<void> _sortParty(List<int> seats) async {
    final a = await _pickSeat("누구의 순서를 바꾸겠습니까?", seats);
    if (a == null) return;
    final b = await _pickSeat("누구와 자리를 교환하겠습니까?", [
      for (final seat in seats)
        if (seat != a) seat,
    ]);
    if (b == null) return;
    await _report(_world.swapSeats(a, b));
  }

  Future<void> _dismissPartyMember(List<int> seats) async {
    final seat = await _pickSeat("누구를 일행에서 제외시키겠습니까?", seats);
    if (seat == null) return;
    final name = partyMemberName(seat);
    final member = _world.member(seat)!;
    final hasGear =
        member.weapon != null || member.shield != null || member.armour != null;
    final sure = await _game.showWindowMenu([
      LoreMessages.text(
        "lore2026_app.lib.application.menu_flows.message.8b0b4f7995e92da6",
        "{arg0} {arg1}일행을 영구히 떠납니다. 내보내겠습니까?",
        {'arg0': josa(name, '은/는'), 'arg1': hasGear ? '착용 장비를 가지고 ' : ''},
      ),
      "아니오",
      "예",
    ]);
    if (sure != 2) return;
    await _report(_world.dismiss(seat));
  }

  // ─────────────────────────────────────────────────── 능력과 물건

  Future<void> _showAbilityMenu() async {
    final changeCasters = _eligibleCasters(_usableChangeSpells);
    final cureCasters = _eligibleCasters(_usableCureSpells);
    final espCasters = _eligibleCasters(_usableEsp);
    final itemUsers = [
      for (final seat in _commandSeats)
        if (_world.member(seat)!.canAct) seat,
    ];
    final items = _usableConsumables(itemUsers);
    final crystals = [
      for (final c in crystalTable)
        if (c.field &&
            _world.countOf(c.key) > 0 &&
            (c.key != CrystalKey.ball || _session.mapKind == MapKind.field))
          c.key,
    ];

    final choices =
        <({String label, bool enabled, Future<void> Function() run})>[
          (
            label: "변화 마법",
            enabled: changeCasters.isNotEmpty,
            run: () => _castChange(changeCasters),
          ),
          (
            label: "치료 마법",
            enabled: cureCasters.isNotEmpty,
            run: () => _castCure(cureCasters),
          ),
          (
            label: "초능력",
            enabled: espCasters.isNotEmpty,
            run: () => _useEsp(espCasters),
          ),
          if (items.isNotEmpty)
            (
              label: "물건 사용",
              enabled: true,
              run: () => _useConsumable(items, itemUsers.first),
            ),
          if (crystals.isNotEmpty)
            (label: "크리스탈 사용", enabled: true, run: () => _useCrystal(crystals)),
        ];
    if (!choices.any((choice) => choice.enabled)) {
      await _game.addLog("능력을 사용할 수 있는 사람이 없습니다.", kind: ConsoleLine.result);
      return;
    }

    final picked = await _game.showWindowMenu(
      ["능력이나 물건을 사용", for (final choice in choices) choice.label],
      disabledChoices: {
        for (final (index, choice) in choices.indexed)
          if (!choice.enabled) index + 1,
      },
    );
    if (picked <= 0) return;
    await choices[picked - 1].run();
  }

  List<int> _eligibleCasters<T>(List<T> Function(int) usable) => [
    for (final seat in _commandSeats)
      if (usable(seat).isNotEmpty) seat,
  ];

  bool _allowsMapAction(MapAction? action) =>
      action == null || HDFieldMagic().blockedHere(action) == null;

  List<int> _usableCureSpells(int caster) => [
    for (final spell in _world.availableCureSpells(caster))
      if (_world.cureTargets(caster, spell).isNotEmpty) spell,
  ];

  List<int> _usableChangeSpells(int caster) => [
    for (final spell in _world.availableChangeSpells(caster))
      if (_world.checkChange(caster, spell) == null &&
          _allowsMapAction(HDFieldMagic.actionOfChangeSpell(spell)))
        spell,
  ];

  Future<void> _castCure(List<int> casters) async {
    final caster = await _pickSeat("누가 마법을 사용하겠습니까?", casters);
    if (caster == null) return;
    final spells = _usableCureSpells(caster);
    final picked = await _game.showWindowMenu([
      "치료 마법 ===>",
      for (final n in spells) spellName(spellAt(SpellSchool.cure, n)!.key),
    ]);
    if (picked <= 0) return;
    final spell = spells[picked - 1];

    int? target;
    if (spell <= 5) {
      target = await _pickSeat("누구에게?", _world.cureTargets(caster, spell));
      if (target == null) return;
    }
    await _report(_world.castCure(caster, spell, target: target));
  }

  Future<void> _castChange(List<int> casters) async {
    final caster = await _pickSeat("누가 마법을 사용하겠습니까?", casters);
    if (caster == null) return;
    final spells = _usableChangeSpells(caster);
    final picked = await _game.showWindowMenu([
      "변화 마법 ===>",
      for (final n in spells) spellName(spellAt(SpellSchool.change, n)!.key),
    ]);
    if (picked <= 0) return;
    final spell = spells[picked - 1];

    int? distance;
    if (spell == 8) {
      distance = await _askTeleportDistance();
      if (distance == null) return;
    }
    final outcome = _world.castChange(caster, spell, distance: distance);
    await _report(outcome);
    final needed = outcome.mapAction;
    if (needed != null) await HDFieldMagic().perform(needed);
  }

  /// 공간 이동의 칸 수 1~9. 기본 5.
  Future<int?> _askTeleportDistance() async {
    final picked = await _game.showWindowMenu([
      "몇 칸을 이동하겠습니까?",
      for (var n = teleportMin; n <= teleportMax; n++)
        LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.db2a26b0466c2b42",
          "{arg0} 칸",
          {'arg0': n},
        ),
    ], initialChoice: teleportDefault - teleportMin + 1);
    return picked <= 0 ? null : picked + teleportMin - 1;
  }

  // ─────────────────────────────────────────────────── 초능력

  bool _allowsEsp(FieldEsp power) {
    if (power.isSightPower) return _session.allowsSightPowers;
    if (power == FieldEsp.telekinesis) {
      return HDTelekinesis().objects.isNotEmpty;
    }
    return power != FieldEsp.farSight || _allowsMapAction(MapAction.farSight);
  }

  String _espLabel(int seat, FieldEsp power) {
    final name = LoreMessages.argument(spellName(fieldEspKey(power)));
    final caster = _world.member(seat)!;
    final cost = fieldEspCostLabel(_world.fieldEspCost(caster, power));
    if (power == FieldEsp.prophecy) return '$name  $cost';
    final parts = [
      cost,
      switch (power) {
        FieldEsp.telekinesis => LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.54c645fec1982a31",
          "사거리 {arg0}칸",
          {'arg0': telekinesisRange(caster.fieldEspSkill)},
        ),
        FieldEsp.farSight => LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.c8b839f65356fee6",
          "반경 {arg0}칸",
          {'arg0': farSightRadius(caster.fieldEspSkill)},
        ),
        FieldEsp.mindReading => LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.4964ab3f2ade80df",
          "{arg0}걸음",
          {'arg0': FieldBuffs.mindReadDuration},
        ),
        _ => LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.4964ab3f2ade80df",
          "{arg0}걸음",
          {'arg0': caster.fieldEspSkill},
        ),
      },
    ];
    return '$name  ${parts.join(' · ')}';
  }

  List<FieldEsp> _usableEsp(int caster) => [
    for (final power in FieldEsp.values)
      if (_world.checkFieldEsp(caster, power) == null && _allowsEsp(power))
        power,
  ];

  Future<void> _useEsp(List<int> casters) async {
    final seat = await _pickSeat("누가 초능력을 사용하겠습니까?", casters);
    if (seat == null) return;

    final powers = _usableEsp(seat);
    final settings = HDLanguageSettings();
    final labels = [
      settings.captureStatic('사용할 초능력 ===>'),
      for (final power in powers) settings.capture(() => _espLabel(seat, power)),
    ];
    final picked = await _game.showWindowMenu(
      labels.map(settings.resolve).toList(),
      localizedItems: labels,
    );
    if (picked <= 0) return;
    final power = powers[picked - 1];
    if (!_allowsEsp(power)) return;

    if (power == FieldEsp.telekinesis) {
      await HDTelekinesis().use(seat);
      return;
    }

    final outcome = _world.castFieldEsp(seat, power);
    await _report(outcome);
    if (power.isSightPower && outcome.ok) return;
    final needed = outcome.mapAction;
    if (needed != null) await HDFieldMagic().perform(needed);
  }

  // ───────────────────────────────────────────────────── 장비

  String _itemCountLabel(String key) =>
      '${LoreMessages.argument(itemName(key))}  x${_world.countOf(key)}';

  Future<void> showEquipment() async {
    final seat = await _pickSeat("누구의 장비입니까?", _commandSeats);
    if (seat == null) return;

    final settings = HDLanguageSettings();
    const slots = [EquipSlot.weapon, EquipSlot.shield, EquipSlot.armour];
    const slotNames = ['무기', '방패', '갑옷'];
    while (true) {
      final m = _world.member(seat);
      if (m == null) return;
      final name = partyMemberName(seat);
      final worn = [m.weapon, m.shield, m.armour];
      final equipmentLabels = [
        settings.capture(
          () => LoreMessages.text(
            "lore2026_app.lib.application.menu_flows.message.b541b2cb1490cc9b",
            "{arg0} — 어느 것을 바꾸겠습니까?",
            {'arg0': partyMemberName(seat)},
          ),
        ),
        for (final (i, key) in worn.indexed)
          settings.capture(
            () => '${LoreMessages.argument(slotNames[i])} - '
                "${LoreMessages.argument(key == null ? '없음' : itemName(key))}",
          ),
      ];
      final part = await _game.showWindowMenu(
        equipmentLabels.map(settings.resolve).toList(),
        localizedItems: equipmentLabels,
      );
      if (part <= 0) return;
      final slot = slots[part - 1];
      final current = worn[part - 1];

      // 이미 찬 자리는 먼저 풀어야 한다.
      if (current != null) {
        final act = await _game.showWindowMenu([itemName(current), "해제한다"]);
        if (act == 1) await _report(_world.unequip(seat, slot));
        continue;
      }

      final candidates = [
        for (final key in _world.backpack.keys)
          if (equipSlotOf(key) == slot && _world.countOf(key) > 0) key,
      ];
      if (candidates.isEmpty) {
        await _game.addLog(
          LoreMessages.text(
            "lore2026_app.lib.application.menu_flows.message.969486b2818a6097",
            "{arg0} 가진 것이 아무것도 없다.",
            {'arg0': josa(name, '은/는')},
          ),
          kind: ConsoleLine.result,
        );
        continue;
      }
      final candidateLabels = [
        settings.captureStatic('무엇을 장착하겠습니까?'),
        for (final key in candidates)
          settings.capture(() {
            final label = _itemCountLabel(key);
            return _world.checkEquip(seat, key) == null
                ? label
                : LoreMessages.text(
                    'menu.equipment.unavailable',
                    '{arg0}  (불가)',
                    {'arg0': label},
                  );
          }),
      ];
      final picked = await _game.showWindowMenu(
        candidateLabels.map(settings.resolve).toList(),
        localizedItems: candidateLabels,
      );
      if (picked <= 0) continue;
      await _report(_world.equip(seat, candidates[picked - 1]));
    }
  }

  Future<void> openDiscardBackpackMenu() => _runMenuFlow(() async {
    final keys = [
      for (final entry in _world.backpack.entries)
        if (entry.value > 0) entry.key,
    ];
    if (keys.isEmpty) return false;

    final picked = await _game.showWindowMenu([
      "어떤 장비를 버리겠습니까?",
      for (final key in keys) _itemCountLabel(key),
    ]);
    if (picked <= 0) return false;
    final key = keys[picked - 1];
    final sure = await _game.showWindowMenu([
      LoreMessages.text(
        "lore2026_app.lib.application.menu_flows.message.f40dac5e0b36628c",
        "{arg0} 1개를 버리겠습니까?",
        {'arg0': itemName(key)},
      ),
      "아니오",
      "예",
    ]);
    if (sure == 2 && _world.take(key)) {
      await _game.addLog(
        LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.8b9a88685bc109f1",
          "{arg0} 1개를 버렸습니다.",
          {'arg0': itemName(key)},
        ),
        kind: ConsoleLine.result,
      );
      _changed();
    }
    return false;
  });

  // ───────────────────────────────────────────────────── 휴식

  Future<void> restHere() async {
    final picked = await _game.showWindowMenu([
      "일행이 여기서 쉴 시간을 지정하십시오.",
      for (var h = 1; h <= 24; h++)
        LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.20e1a2d4f2c3230d",
          "{arg0} 시간",
          {'arg0': h},
        ),
    ], initialChoice: _world.options.restHours.clamp(1, 24));
    if (picked <= 0) return;

    await HDFieldRules().rest(picked);
    // 쉬는 동안 예약한 시각에 닿았으면 그 사건이 이어진다.
    await HDFieldRules().checkTimer();
  }

  // ─────────────────────────────────────────────────── 물품 사용

  Map<ConsumableDef, List<int>> _usableConsumables(List<int> users) {
    final items = <ConsumableDef, List<int>>{};
    if (users.isEmpty) return items;
    for (final item in consumableTable) {
      final key = item.key;
      if (_world.countOf(key) <= 0) continue;
      final mapAction = switch (key) {
        ItemKey.seeingOrb => MapAction.showMap,
        ItemKey.warpOrb => MapAction.teleport,
        _ => null,
      };
      if (!_allowsMapAction(mapAction)) continue;
      final recipients = [
        for (final seat in item.needsTarget ? _world.presentSeats : users)
          if (consumableTargetBlocked(key, _world.member(seat)!) == null) seat,
      ];
      if (recipients.isNotEmpty) items[item] = recipients;
    }
    return items;
  }

  Future<void> _useConsumable(
    Map<ConsumableDef, List<int>> items,
    int firstUser,
  ) async {
    final available = items.keys.toList();
    final picked = await _game.showWindowMenu([
      "사용할 물건 ===>",
      for (final c in available) _itemCountLabel(c.key),
    ]);
    if (picked <= 0) return;
    final item = available[picked - 1];
    final key = item.key;

    var user = firstUser;
    int? target;
    final affectsUser =
        key == ItemKey.hpPotion ||
        key == ItemKey.mpPotion ||
        key == ItemKey.antidoteHerb;
    if (item.needsTarget || affectsUser) {
      final recipient = await _pickSeat("누구에게?", items[item]!);
      if (recipient == null) return;
      if (item.needsTarget) {
        target = recipient;
      } else {
        user = recipient;
      }
    }

    var distance = teleportDefault;
    if (key == ItemKey.warpOrb) {
      final d = await _askTeleportDistance();
      if (d == null) return;
      distance = d;
    }

    // 효과가 없을 때는 한 번 묻는다 (기획서의 권고 — 원작은 그냥 사라졌다).
    if (_world.consumableWouldBeWasted(key, user: user, target: target) !=
        null) {
      final sure = await _game.showWindowMenu([
        "지금 써도 효과가 없습니다. 그래도 쓰겠습니까?",
        "쓰지 않는다",
        "쓴다",
      ]);
      if (sure != 2) return;
    }

    final outcome = _world.useConsumable(
      key,
      user: user,
      target: target,
      distance: distance,
      rng: HDFieldRules().rng,
    );
    await _report(outcome);
    final needed = outcome.mapAction;
    if (needed != null) await HDFieldMagic().perform(needed);
  }

  Future<void> _useCrystal(List<String> usable) async {
    final picked = await _game.showWindowMenu([
      "사용할 크리스탈 ===>",
      for (final key in usable) _itemCountLabel(key),
    ]);
    if (picked <= 0) return;
    final key = usable[picked - 1];

    final outcome = _world.useCrystal(key, rng: HDFieldRules().rng);
    await _report(outcome);

    // 이야기가 정하는 크리스탈: 이 맵의 스크립트가 답한다. 아무도 답하지
    // 않으면 반응이 없는 것이다.
    if (outcome.has<StoryCrystalUsed>()) {
      final engine = HDScriptEngine()..usedItemKey = key;
      final before = _session.gameOption.toJson().toString();
      if (_session.currentMapCm2Path != null) {
        await engine.runMapMode(HDScriptMode.item);
      }
      engine.usedItemKey = '';
      final reacted =
          engine.pendingNavigation != null ||
          engine.handled ||
          before != _session.gameOption.toJson().toString();
      if (!reacted) {
        await _game.addLog("크리스탈에는 아무런 반응이 없었다.", kind: ConsoleLine.result);
      }
    }
  }

  // ──────────────────────────────────────────────── 게임 선택 상황

  Future<bool> selectGameOption() async {
    final selected = await _game.showWindowMenu([
      "게임 선택 상황",
      "난이도 조절",
      "이전의 게임을 재개",
      "현재의 게임을 저장",
      "단축키 설명",
      "게임을 마침",
      "자동 전투 중단 설정",
    ]);
    switch (selected) {
      case 1:
        await selectDifficulty();
      case 2:
        if (await selectLoadMenu()) throw GameReloadException();
      case 3:
        await selectSaveMenu();
      case 4:
        await _showShortcutHelp();
        return true;
      case 5:
        await processGameOver(0);
      case 6:
        await selectAutoBattleStop();
    }
    return false;
  }

  Future<void> selectAutoBattleStop() async {
    final options = _world.options;
    const thresholds = [0, 25, 50, 75];
    final current = thresholds.indexOf(options.autoStopHpPercent);
    final choice = await _game.showWindowMenu([
      '자동 전투를 중단할 생명력 기준',
      'HP 기준 사용 안 함',
      '25% 이하',
      '50% 이하 (기본)',
      '75% 이하',
    ], initialChoice: current < 0 ? 3 : current + 1);
    if (choice <= 0 || choice > thresholds.length) return;
    options.autoStopHpPercent = thresholds[choice - 1];
    await _game.addLog('자동 전투 중단 조건을 변경했습니다.', kind: ConsoleLine.result);
  }

  Future<void> _showShortcutHelp() async {
    _game.clearLogs();
    for (final line in const [
      "[ 필드 단축키 설명 ]",
      "방향키 - 이동",
      "Enter - 상호작용",
      "Esc / Space - 주 메뉴",
      "P / F1 - 일행의 상황",
      "I / F2 - 물품 / 크리스탈 전환",
      "V / F3 - 개인의 상황 (인물 순환)",
      "Q / F4 - 건강 상태 전환",
      "C / U - 능력이나 물건 사용",
      "E - 초능력 사용",
      "W - 무기 장착 및 해제",
      "R - 휴식",
      "G - 게임 선택 상황",
    ]) {
      await _game.addLog(line, kind: ConsoleLine.result);
    }
  }

  Future<void> selectDifficulty() async {
    final o = _world.options;
    final most = await _game.showWindowMenu([
      "한 번에 출현하는 적들의 최대치를 기입하십시오",
      for (var n = 3; n <= 8; n++)
        LoreMessages.text(
          "lore2026_app.lib.application.menu_flows.message.3150fd42ede75463",
          "{arg0}명의 적들",
          {'arg0': n},
        ),
    ], initialChoice: o.maxEnemies.clamp(3, 8) - 2);
    if (most <= 0) return;
    o.maxEnemies = most + 2;

    // 화면의 순서는 「피하고 싶다」가 위 — 전투 성향 5 가 가장 드물다.
    final mood = await _game.showWindowMenu([
      "일행들의 지금 성격은 어떻습니까?",
      "일부러 전투를 피하고 싶다",
      "너무 잦은 전투는 원하지 않는다",
      "마주친 적과는 전투를 하겠다",
      "보이는 적들과는 모두 전투하겠다",
      "그들은 피에 굶주려 있다",
    ], initialChoice: 6 - o.encounterTendency.clamp(1, 5));
    if (mood <= 0) return;
    o.encounterTendency = 6 - mood;

    final finish = await _game.showWindowMenu([
      "의식 불명인 적까지 공격하겠습니까?",
      "물론 그렇다",
      "그렇지 않다",
    ], initialChoice: o.attackUnconscious ? 1 : 2);
    if (finish <= 0) return;
    o.attackUnconscious = finish == 1;
    await _game.addLog("난이도 설정을 변경했습니다.", kind: ConsoleLine.result);
  }

  // ─────────────────────────────────────────────── 저장 · 불러오기

  static const List<String> _slotNames = [
    "본 게임 데이타",
    "게임 데이타 1 (부)",
    "게임 데이타 2 (부)",
    "게임 데이타 3 (부)",
  ];

  Future<List<String>> _slotLabels() async {
    final labels = <String>[];
    for (var i = 0; i < HDSaveManager.slotCount; i++) {
      final s = await HDSaveManager.summary(i);
      labels.add(
        s == null
            ? LoreMessages.text(
                "lore2026_app.lib.application.menu_flows.message.bd30eb5bd741e1bf",
                "{arg0} — 비어 있음",
                {'arg0': _slotNames[i]},
              )
            : LoreMessages.text(
                "lore2026_app.lib.application.menu_flows.message.de2d98b648764736",
                "{arg0} — 제{arg1}부 {arg2} · {arg3}",
                {
                  'arg0': _slotNames[i],
                  'arg1': s.episode,
                  'arg2': LoreMessages.literalName(s.name),
                  'arg3': s.mapTitle,
                },
              ),
      );
    }
    return labels;
  }

  /// 불러올 칸을 고르고 불러온다. 불러왔으면 true — 부른 쪽이
  /// `GameReloadException` 으로 돌던 스크립트를 접는다.
  Future<bool> selectLoadMenu() async {
    final selected = await _game.showWindowMenu([
      "불러 내고 싶은 게임을 선택하십시오.",
      ...await _slotLabels(),
    ]);
    if (selected <= 0) return false;

    await _game.addLog("저장했던 게임을 다시 불러옵니다", kind: ConsoleLine.result);
    if (await HDSaveManager.loadGame(selected - 1)) {
      _session.sessionId++;
      _game.clearLogs();
      return true;
    }
    await _game.addLog("저장된 데이타가 없습니다!", kind: ConsoleLine.result);
    return false;
  }

  Future<bool> selectSaveMenu() async {
    final selected = await _game.showWindowMenu([
      "게임의 저장 장소를 선택하십시오.",
      ...await _slotLabels(),
    ]);
    if (selected <= 0) return false;

    await _game.addLog("현재의 게임을 저장합니다", kind: ConsoleLine.result);
    final ok = await HDSaveManager.saveGame(selected - 1);
    await _game.addLog(ok ? "성공했습니다" : "저장하지 못했습니다.", kind: ConsoleLine.result);
    return ok;
  }

  // ─────────────────────────────────────────────────── 게임 오버

  /// [exitCode] — 0 플레이어가 끝내기를 골랐다 · 1 필드에서 전멸 ·
  /// 2 전투에서 패배 (원작 `EXITCODE_*`).
  ///
  /// 불러오기를 고르면 `GameReloadException` 을 던져 돌던 스크립트를 접고,
  /// 아니면 제목 화면으로 돌아간다. **프로그램을 끝내지 않는다** — 웹과
  /// 휴대폰에서는 「끝낸다」가 없다.
  Future<void> processGameOver(int exitCode) async {
    if (exitCode == 0) {
      final res = await _game.showWindowMenu([
        "정말로 끝내겠습니까?",
        "<< 아니오 >>",
        "<<   예   >>",
      ]);
      if (res != 2) return;
      await HDTitleFlow().returnToTitle(farewell: true);
      throw GameReloadException();
    }

    _game.clearLogs();
    await _game.addLog(
      exitCode == 2 ? "@C일행은 모두 전투에서 패했다!!@@" : "@C일행은 모험 중에 모두 목숨을 잃었다.@@",
    );
    await _game.waitForAnyKey();

    final res = await _game.showWindowMenu([
      "어떻게 하시겠습니까?",
      "이전의 게임을 재개한다",
      "게임을 끝낸다",
    ]);
    if (res == 1 && await selectLoadMenu()) throw GameReloadException();
    await HDTitleFlow().returnToTitle();
    throw GameReloadException();
  }
}
