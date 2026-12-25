import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/menu_flows.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/domain/console/localized_message.dart';
import 'package:lore2026_app/hd_game_main.dart';

import 'fake_hosts.dart';

class _WaitingMenu extends ScriptedUi {
  _WaitingMenu() : super((_) => 0);

  final selection = Completer<int>();
  int openings = 0;

  @override
  Future<int> showWindowMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    Set<int> disabledChoices = const {},
    int? x,
    int? y,
    bool centered = false,
    int maxVisibleItems = 6,
    List<HDLocalizedMessage>? localizedItems,
  }) {
    openings++;
    return selection.future;
  }
}

class _DelayedMapScript extends DiskAssets {
  _DelayedMapScript(this.scriptPath);

  final String scriptPath;
  final loading = Completer<void>();
  final release = Completer<void>();

  @override
  Future<String> loadString(String path) async {
    if (path == scriptPath && !loading.isCompleted) {
      loading.complete();
      await release.future;
    }
    return super.loadString(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final session = HDGameSession();
  final engine = HDScriptEngine();

  void bind(ScriptedUi ui, {DiskAssets? assets}) {
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: assets ?? DiskAssets(),
    );
  }

  void requestDungeon() {
    engine.pendingNavigation = (
      path: 'E1_DungeonEvil',
      hasExplicit: true,
      nx: 24,
      ny: 43,
    );
  }

  tearDown(() {
    session.party.isMoving = false;
    session.resetToTitle();
    HDHosts().reset();
  });

  test('ESC cannot swallow the step onto the Panzer Viper trigger', () async {
    const encounterLine = '금속으로 된 어떤 적이 나타났다';
    final ui = _WaitingMenu()
      ..onLine = (line) {
        // The encounter entry is the assertion; the fight has its own tests.
        if (line.contains(encounterLine)) throw GameReloadException();
      };
    bind(ui);
    await session.init();
    requestDungeon();
    await engine.executePendingNavigation();

    // Feed the same in-flight state and completion order as HDPlayerSprite.
    session.party.isMoving = true;
    game.processKey(LogicalKeyboardKey.escape);
    final menusWhileMoving = ui.openings;
    session.party.move(0, -1);
    final tileEvent = game.checkTileEvent(session.party.x, session.party.y);
    session.party.isMoving = false;
    ui.selection.complete(0);
    await tileEvent;
    await Future<void>.delayed(Duration.zero);

    expect(menusWhileMoving, 0);
    expect(ui.lines.any((line) => line.contains(encounterLine)), isTrue);
  });

  test(
    'map commands wait for the destination script to finish loading',
    () async {
      final ui = ScriptedUi((_) => 0);
      final assets = _DelayedMapScript('assets/ep1/DungeonEvil.cm2');
      bind(ui, assets: assets);
      await session.init();
      requestDungeon();
      final releaseSource = Completer<void>();
      final sourceAction = HDTileEventDispatcher().runExclusive(
        () => releaseSource.future,
      );
      final arriving = engine.executePendingNavigation();
      await assets.loading.future;
      releaseSource.complete();
      await sourceAction;
      try {
        expect(session.map, isNull);
        expect(engine.executePendingNavigation(), same(arriving));
        await HDMenuFlows().showMainMenu();
        expect(game.isScriptRunning, isTrue);
        expect(ui.menus, isEmpty);
      } finally {
        assets.release.complete();
        await arriving;
      }

      expect(game.isScriptRunning, isFalse);
      expect((session.party.x, session.party.y), (24, 43));
      await HDMenuFlows().showMainMenu();
      expect(ui.menus, hasLength(1));
    },
  );

  test('로어대륙의 첫 화면은 로어성 출구가 아닌 도착 좌표를 사용한다', () async {
    final ui = ScriptedUi((_) => 1);
    final assets = _DelayedMapScript('assets/ep1/Lore.cm2');
    bind(ui, assets: assets);
    await session.init();
    engine.pendingNavigation = (
      path: 'E1_CastleLore',
      hasExplicit: true,
      nx: 50,
      ny: 95,
    );
    await engine.executePendingNavigation();
    session.gameOption.flags['SKELETON_OFFERED'] = true;

    (int, int, int)? firstFieldPose;
    void captureFirstFieldPose() {
      if (session.map != null && session.mapInfo?.name == 'E1_Lore') {
        firstFieldPose ??= (
          session.party.x,
          session.party.y,
          session.party.faced,
        );
      }
    }

    session.addListener(captureFirstFieldPose);
    addTearDown(() => session.removeListener(captureFirstFieldPose));

    await game.checkTileEvent(50, 95);
    expect(engine.pendingNavigation?.path, 'E1_Lore');
    final arriving = engine.executePendingNavigation();
    await assets.loading.future;
    try {
      expect(session.map, isNull);
      expect(firstFieldPose, isNull);
      expect((session.party.x, session.party.y), (50, 95));
    } finally {
      assets.release.complete();
      await arriving;
    }

    // CM2의 (20,12)는 엔진의 (19,11)이고, 성 입구는 그 위에 있다.
    expect(firstFieldPose, (19, 11, 0));
    expect(session.mapInfo?.name, 'E1_Lore');
    expect(session.mapRuntime.hasEncounters, isTrue);
  });
}
