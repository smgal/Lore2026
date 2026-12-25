import 'package:lore_world/lore_world.dart';

import '../domain/lighting/sight_calculator.dart';
import '../domain/lighting/wall_sight.dart';
import '../domain/map/actor.dart';
import '../domain/map/map_model.dart';
import '../domain/map/telekinesis.dart';
import '../domain/map/tile_properties.dart';
import '../domain/window/selection_window_data.dart';
import 'game_session.dart';
import 'language_settings.dart';
import 'ports/host_binding.dart';
import 'ports/ui_host.dart';
import 'window_manager.dart';
import 'world_text.dart';

class HDTelekinesis {
  static final HDTelekinesis _instance = HDTelekinesis._();
  factory HDTelekinesis() => _instance;
  HDTelekinesis._();

  final _session = HDGameSession();
  final _sight = HDWallSight(radius: 5, tileSize: 32);
  HDTelekinesisPreview? preview;
  List<HDTelekineticObject> get objects =>
      _session.mapRuntime.telekinesisObjects;
  HDCell get _partyCell => (_session.party.x, _session.party.y);
  LoreWorld get _world => _session.party.world;
  String _positionKey(HDTelekineticObject object) =>
      'TELEKINESIS_${_session.gameOption.mapName}_${object.id}';

  bool completed(HDTelekineticObject object) =>
      _session.gameOption.flag(object.completedFlag);
  MapUnit? _unit(HDCell p) => _session.map?.getUnit(p.$1, p.$2);
  bool _present(HDTelekineticObject object) =>
      _unit(object.position)?.ixObj0 == object.sprite;

  void _refresh() {
    _session.mapVersion++;
    _session.party.notifyListeners();
    HDHosts().ui.refresh();
  }

  /// 등록은 맵의 실제 L2 스프라이트를 읽는다. 일반 오브젝트는 등록되지 않는다.
  bool register(HDTelekineticObject object) {
    if (!object.contains(object.start) ||
        !_present(object) ||
        object.sprite <= 0 ||
        object.completedFlag.isEmpty ||
        objects.any((o) => o.id == object.id || o.start == object.start)) {
      return false;
    }
    final unit = _unit(object.start)!;
    if (unit.ixObj1 != 0) return false;
    final floor = MapUnit(
      ixTile: unit.ixTile,
      ixDecor: unit.ixDecor,
      ixEvent: unit.ixEvent,
      shadow: unit.shadow,
    );
    if (!_supportsObject(object, floor, object.start)) return false;
    object.underEvent = unit.ixEvent;
    objects.add(object);
    return true;
  }

  /// 모든 시작 타일을 먼저 비우고, 저장된 위치를 재배치한다.
  /// 완성된 열쇠는 다시 만들지 않는다.
  void restore() {
    for (final object in objects) {
      if (_present(object)) _remove(object);
    }
    final destinations = <HDTelekineticObject, HDCell>{};
    for (final object in objects) {
      if (completed(object) && object.key) continue;
      final saved = _session.gameOption.variable(_positionKey(object));
      destinations[object] = completed(object)
          ? object.finish
          : saved == 0
          ? object.start
          : (saved ~/ 1000 - 1, saved % 1000 - 1);
    }
    final valid =
        destinations.values.toSet().length == destinations.length &&
        destinations.entries.every(
          (entry) =>
              entry.key.contains(entry.value) &&
              _canPlace(entry.key, entry.value, checkParty: false),
        );
    for (final entry in destinations.entries) {
      final object = entry.key;
      final target = valid
          ? entry.value
          : (completed(object) ? object.finish : object.start);
      if (_canPlace(object, target, checkParty: false)) {
        _place(object, target);
        _save(object);
      }
    }
    _refresh();
  }

  void _remove(HDTelekineticObject object) {
    final unit = _unit(object.position)!;
    unit.ixObj0 = 0;
    unit.ixEvent = object.underEvent;
  }

  void _place(HDTelekineticObject object, HDCell target) {
    final unit = _unit(target)!;
    object.position = target;
    object.underEvent = unit.ixEvent;
    unit.ixObj0 = object.sprite;
    if (!HDTileProperties.isOpening(unit)) {
      HDTileProperties.setUnitAction(unit, HDTileAction.none);
    }
  }

  void _save(HDTelekineticObject object) {
    _session.gameOption.variables[_positionKey(object)] =
        (object.position.$1 + 1) * 1000 + object.position.$2 + 1;
  }

  bool _actorAt(HDCell p) => _session.actors.values.any((actor) {
    final (x, y) = actor.positionAt(HDActorClock.nowMs);
    return (actor.x, actor.y) == p || (x.round(), y.round()) == p;
  });

  bool _canPlace(
    HDTelekineticObject object,
    HDCell p, {
    bool checkParty = true,
  }) {
    final unit = _unit(p);
    if (unit == null ||
        unit.ixObj0 != 0 ||
        unit.ixObj1 != 0 ||
        (checkParty && p == _partyCell) ||
        _actorAt(p)) {
      return false;
    }
    return _supportsObject(object, unit, p);
  }

  bool _supportsObject(HDTelekineticObject object, MapUnit unit, HDCell p) {
    final action = HDTileProperties.getUnitAction(unit);
    final ground = _session.map!.tileOverrides[unit.ixTile] ?? unit.ixTile;
    if (HDTileProperties.isOpening(unit, effectiveGround: ground)) {
      return object.key && object.contains(p) && action == HDTileAction.none;
    }
    if (HDTileProperties.blocksSight(ground)) return false;
    return action == HDTileAction.move ||
        (p == object.plate && action == HDTileAction.event);
  }

  bool _visible(HDCell p) {
    final unit = _unit(p);
    if (unit == null ||
        _session.mapRuntime.darkZone ||
        _sight.brightness(p.$1.toDouble(), p.$2.toDouble()) <= 0) {
      return false;
    }
    final sightRange = HDSightCalculator.sightRangeFor(
      world: _world,
      mapType: _session.gameOption.mapType,
      darkZone: _session.mapRuntime.darkZone,
    );
    return unit.shadow < 15 ||
        _session.lightAreas.isLit(p.$1, p.$2) ||
        HDSightCalculator.lightBitFor(
              mapX: p.$1,
              mapY: p.$2,
              playerX: _partyCell.$1,
              playerY: _partyCell.$2,
              sightRange: sightRange,
            ) !=
            0;
  }

  List<HDTelekinesisPlan> plans(int seat) {
    final map = _session.map;
    final caster = _world.member(seat);
    if (map == null ||
        caster == null ||
        _world.checkFieldEsp(seat, FieldEsp.telekinesis) != null) {
      return [];
    }
    final range = telekinesisRange(caster.fieldEspSkill);
    final origin = _partyCell;
    _sight.update(map, origin.$1, origin.$2);
    final result = <HDTelekinesisPlan>[];
    for (final object in objects) {
      final source = object.position;
      if (completed(object) ||
          !_present(object) ||
          source == origin ||
          telekinesisDistance(origin, source) > range ||
          !_visible(source)) {
        continue;
      }
      for (final motion in HDTelekinesisMotion.values) {
        if (!object.permits(caster.fieldEspSkill, motion)) continue;
        final target = telekinesisDestination(origin, source, motion);
        final acquire =
            target == origin &&
            object.key &&
            motion == HDTelekinesisMotion.pull;
        if (telekinesisDistance(origin, target) > range || !_visible(target)) {
          continue;
        }
        if (!acquire &&
            (!object.contains(target) || !_canPlace(object, target))) {
          continue;
        }
        if (source.$1 != target.$1 &&
            source.$2 != target.$2 &&
            (!_canPlace(object, (source.$1, target.$2)) ||
                !_canPlace(object, (target.$1, source.$2)))) {
          continue;
        }
        result.add(HDTelekinesisPlan(object, motion, target, acquire: acquire));
      }
    }
    return result;
  }

  /// 최종 확인 시 비용·충돌·시야를 다시 확인한다. 이동과 차감은 동기적으로 적용한다.
  Outcome? cast(int seat, HDTelekinesisPlan selected) {
    final plan = plans(seat)
        .where(
          (plan) =>
              identical(plan.object, selected.object) &&
              plan.motion == selected.motion &&
              plan.destination == selected.destination,
        )
        .firstOrNull;
    if (plan == null) return null;
    final outcome = _world.castFieldEsp(seat, FieldEsp.telekinesis);
    if (!outcome.ok) return outcome;
    _remove(plan.object);
    if (plan.acquire) {
      _session.gameOption.flags[plan.object.completedFlag] = true;
      _session.gameOption.variables.remove(_positionKey(plan.object));
    } else {
      _place(plan.object, plan.destination);
      _save(plan.object);
    }
    _refresh();
    return outcome;
  }

  bool reset(List<String> ids) {
    final group = objects.where((o) => ids.contains(o.id)).toList();
    if (group.length != ids.toSet().length ||
        group.isEmpty ||
        group.any((o) => completed(o) || !_present(o))) {
      return false;
    }
    final occupied = group.map((o) => o.position).toSet();
    for (final object in group) {
      if (object.start == _partyCell || _actorAt(object.start)) return false;
      if (!occupied.contains(object.start) &&
          !_canPlace(object, object.start)) {
        return false;
      }
    }
    for (final object in group) {
      _remove(object);
    }
    for (final object in group) {
      _place(object, object.start);
      _save(object);
    }
    _refresh();
    return true;
  }

  bool complete(String id) {
    final object = objects.where((o) => o.id == id).firstOrNull;
    if (object == null ||
        object.key ||
        completed(object) ||
        !_present(object) ||
        object.position != object.finish) {
      return false;
    }
    _session.gameOption.flags[object.completedFlag] = true;
    _refresh();
    return true;
  }

  Future<void> use(int seat) async {
    final available = plans(seat);
    final ui = HDHosts().ui;
    if (available.isEmpty) {
      await ui.addLog('조작할 수 있는 물체가 없습니다.', kind: ConsoleLine.result);
      return;
    }
    final targets = available.map((p) => p.object).toSet().toList();
    final state = HDTelekinesisPreview(available);
    preview = state;
    final settings = HDLanguageSettings();
    final labels = [
      settings.captureStatic('염동력으로 조작할 물체'),
      for (final object in targets)
        settings.capture(() {
          final name = LoreMessages.argument(object.label);
          final actions = available
              .where((plan) => plan.object == object)
              .map((plan) => LoreMessages.argument(plan.label))
              .join('/');
          return '$name (${object.position.$1 + 1}, ${object.position.$2 + 1}) · $actions ';
        }),
    ];
    List<String> resolveLabels() => labels.map(settings.resolve).toList();
    final window = HDSelectionWindow(
      choices: resolveLabels(),
      localizedChoices: resolveLabels,
      x: 288,
      y: 48,
    );
    void updateSelection() {
      state.selected = targets[window.selectedIndex - 1];
      ui.refresh();
    }

    try {
      updateSelection();
      window.addListener(updateSelection);
      HDWindowManager().addWindow(window);
      final int picked;
      try {
        picked = await window.result;
      } finally {
        window.removeListener(updateSelection);
        HDWindowManager().removeWindow(window);
      }
      if (picked <= 0) return;
      final object = targets[picked - 1];
      state.selected = object;
      final motions = available.where((p) => p.object == object).toList();
      final choice = motions.length == 1
          ? 1
          : await ui.showWindowMenu(
              [
                LoreMessages.text(
                  "lore2026_app.lib.application.telekinesis.message.0aa001d5dab550ab",
                  "{arg0} 조작",
                  {'arg0': object.label},
                ),
                for (final plan in motions) plan.label,
                '취소',
              ],
              x: 288,
              y: 48,
            );
      if (choice <= 0 || choice > motions.length) return;
      final plan = motions[choice - 1];
      state.chosen = plan;
      ui.refresh();
      final caster = _world.member(seat)!;
      final price = fieldEspCostLabel(
        _world.fieldEspCost(caster, FieldEsp.telekinesis),
      );
      final confirm = await ui.showWindowMenu(
        [
          LoreMessages.text(
            'menu.telekinesis.confirm',
            '{arg0} {arg1} {arg2}',
            {'arg0': object.label, 'arg1': plan.label, 'arg2': price},
          ),
          plan.acquire
              ? '직접 획득'
              : LoreMessages.text(
                  "lore2026_app.lib.application.telekinesis.message.d30b9ce7bd5bc8dc",
                  "{arg0} 시전",
                  {'arg0': plan.label},
                ),
          '취소',
        ],
        x: 288,
        y: 48,
      );
      if (confirm != 1) return;
      final outcome = cast(seat, plan);
      if (outcome == null) {
        await ui.addLog('물체를 움직일 수 없습니다.', kind: ConsoleLine.result);
        return;
      }
      for (final line in worldLines(outcome)) {
        await ui.addLog(line, kind: ConsoleLine.result);
      }
      if (outcome.ok)
        await ui.addLog(
          plan.acquire
              ? LoreMessages.text(
                  "lore2026_app.lib.application.telekinesis.message.e08f9570b22876fb",
                  "{arg0}을 얻었습니다.",
                  {'arg0': object.label},
                )
              : LoreMessages.text(
                  "lore2026_app.lib.application.telekinesis.message.58a9fa87f1b2b474",
                  "{arg0}을 한 칸 움직였습니다.",
                  {'arg0': object.label},
                ),
          kind: ConsoleLine.result,
        );
    } finally {
      preview = null;
      ui.refresh();
    }
  }
}
