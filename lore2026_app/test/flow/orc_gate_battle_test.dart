import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/battle_bridge/cm2_battle_adapter.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore_world/lore_world.dart';

import 'fake_hosts.dart';

class _ConsoleUi extends ScriptedUi {
  _ConsoleUi(super.answer);

  int _pageStart = 0;
  List<String> get page => plainLines.sublist(_pageStart);
  final pauses = <List<String>>[];

  @override
  void clearLogs({bool keepResults = false}) => _pageStart = lines.length;

  @override
  Future<void> waitForAnyKey() async => pauses.add(page);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('오크 문지기에게 2번을 고르면 새 페이지에서 전투가 시작된다', () async {
    final session = HDGameSession();
    final battle = HDCm2BattleAdapter()..seedOverride = 7;
    addTearDown(() {
      battle.seedOverride = null;
      HDHosts().reset();
    });

    List<String>? choicePage;
    List<String>? firstTurnPage;
    List<List<String>>? pausesBeforeFirstTurn;
    late final _ConsoleUi ui;
    ui = _ConsoleUi((items) {
      if (items.contains('당신들을 쓰러뜨리고 지나가야겠소')) {
        choicePage = ui.page;
        return 2;
      }
      if (items.first.contains('전투 모드')) {
        firstTurnPage ??= ui.page;
        pausesBeforeFirstTurn ??= List.of(ui.pauses);
        return items.indexWhere((item) => item.startsWith('⚔ 공격'));
      }
      if (items.first.contains('항복했다')) return 1;
      if (items.first.contains('공격할 적')) return 1;
      throw StateError('예상하지 못한 메뉴: ${items.first}');
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await session.init();
    session.resetToTitle();
    final hero = rosterEp1['hercules']!.build()
      ..level = 15
      ..hp = 9999;
    session.party.world = LoreWorld.newGame(Episode.ep3, hero)
      ..give('weapon.long_sword')
      ..equip(0, 'weapon.long_sword');
    expect(await session.loadMapFromFile('E3_OrcTown'), isTrue);
    session.party.setPosition(24, 43); // (25,44), 문지기 바로 아래

    await HDTileEventDispatcher().check(
      map: session.map,
      party: session.party,
      host: ui,
      x: 24,
      y: 42,
      isInteraction: true,
    );

    expect(choicePage, contains('오크 문지기: 썩 물러나시오!!'));
    expect(pausesBeforeFirstTurn, [
      ['적이 출현했다 !!!'],
    ]);
    expect(firstTurnPage, ['· --- 1번째 턴 ---']);
    expect(session.gameOption.flag('ORC_GATE_OPEN'), isTrue);
  });
}
