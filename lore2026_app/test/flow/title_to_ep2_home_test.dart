import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lore2026_app/application/title_flow.dart';

import 'fake_hosts.dart';

class _CancelCreationUi extends ScriptedUi {
  _CancelCreationUi(super.answer);

  var namePrompts = 0;

  @override
  Future<String?> askText(String prompt, {int maxLength = 8, String initial = ''}) async {
    namePrompts++;
    return namePrompts == 2 ? null : name;
  }
}

/// 제목 화면에서 제2부를 고르고, 캐릭터를 만들어 로어성의 주인공의 집에서
/// 혼자 깨어나기까지 (2nd/04 §4.1).
int _answer(List<String> items) {
  final q = items.first;
  if (q.contains('3부작')) return 1;
  if (q == '새로운 게임 시작하기') return 2; // 제2부 「다크 메이지 실리안 카미너스」
  if (q == '캐릭터 생성 방법을 고르십시오') return 1;
  if (q.contains('성별')) return 1;
  if (q.contains('당신의 선택은')) return 1;
  if (q.contains('민첩성에 줄 점수')) return 15;
  if (q.contains('정확성에 줄 점수')) return 9;
  if (q.contains('이대로 하겠습니까')) return 1;
  if (q.contains('계급을 고르십시오')) return 1;
  if (q.contains('점수를 더하겠습니까')) return 1;
  if (q.contains('만족합니까')) return 1;
  throw StateError('물음이 예상 밖이다: $q');
}

void main() {
  late ScriptedUi ui;

  setUp(() async {
    ui = ScriptedUi(_answer);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(HDGameSession().party.move),
      assets: DiskAssets(),
    );
    await HDGameSession().init();
    HDGameSession().resetToTitle();
  });

  tearDown(HDHosts().reset);

  test('첫 화면에서 이어하기는 저장된 게임을 열고 캐릭터 생성을 건너뛴다', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = HDLanguageSettings();
    await settings.init();
    await settings.select(HDLanguage.english);
    final session = HDGameSession();
    await HDTitleFlow().run();
    await HDScriptEngine().executePendingNavigation();
    expect(settings.selected, HDLanguage.english);
    expect(await HDSaveManager.saveGame(0), isTrue);
    session.resetToTitle();
    await settings.select(HDLanguage.draconian);
    await settings.init();

    final loadUi = ScriptedUi((items) {
      if (items.first == HDTitleFlow.trilogyTitle) return 2;
      expect(items.first, contains('불러 내고 싶은 게임'));
      expect(items.singleWhere((s) => s.contains('슴갈')), startsWith('제2부'));
      return 1;
    });
    HDHosts().bind(
      ui: loadUi,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await HDTitleFlow().run();
    expect(loadUi.episodeTitles, isEmpty);
    expect(loadUi.openingLines, isEmpty);
    expect(session.mapInfo?.name, 'E2_CastleLore');
    expect(session.screenMode, HDScreenMode.inGame);
    expect(settings.selected, HDLanguage.draconian);
    await settings.init();
    expect(settings.selected, HDLanguage.draconian);
  });

  test('생성을 취소하면 첫 메뉴에서 다른 편을 바로 고를 수 있다', () async {
    var visits = 0;
    var cancel = true;
    ui = _CancelCreationUi((items) {
      if (items.first == HDTitleFlow.trilogyTitle) return 1;
      if (items.first == HDTitleFlow.newGameLabel) {
        visits++;
        return visits == 1 ? 3 : 2;
      }
      if (cancel && items.first.contains('성별')) {
        cancel = false;
        return 0;
      }
      if (items.first.contains('캐릭터 만들기를 그만두고')) return 2;
      return _answer(items);
    });
    HDHosts().bind(ui: ui, movement: InstantMovement(HDGameSession().party.move), assets: DiskAssets());
    await HDTitleFlow().run();
    expect(visits, 2);
    expect(ui.episodeTitles, [3, 2]);
    expect(HDScriptEngine().pendingNavigation?.path, 'E2_CastleLore');
    await HDScriptEngine().executePendingNavigation();
  });

  test('제목 → 제2부 → 캐릭터 만들기 → 로어성 주인공의 집 (10,48)', () async {
    await HDTitleFlow().run();

    final engine = HDScriptEngine();
    expect(engine.pendingNavigation?.path, 'E2_CastleLore');
    await engine.executePendingNavigation();

    final session = HDGameSession();
    final world = session.party.world;

    expect(ui.episodeTitles, [2]);
    expect(ui.openingLines.single, hasLength(35));
    expect(ui.openingLines.single[1], contains('타임 워커 알비레오'));
    expect(world.episode, Episode.ep2);
    // 혼자 시작한다 — 2~6번 자리가 비어 있다.
    expect([for (var s = 1; s < Seat.count; s++) world.member(s)], everyElement(isNull));

    expect(session.mapInfo?.name, 'E2_CastleLore');
    expect((session.party.x, session.party.y), (9, 47));
    expect(world.calendar.year, 774);
    expect((world.calendar.month, world.calendar.day, world.calendar.hour), (1, 19, 10));
  });
}
