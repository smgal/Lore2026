import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/title_flow.dart';

import 'fake_hosts.dart';

class _AutomaticCreationUi extends ScriptedUi {
  _AutomaticCreationUi(super.answer);

  @override
  Future<String?> askText(
    String prompt, {
    int maxLength = 8,
    String initial = '',
  }) async => throw StateError('자동 생성에서 이름을 직접 묻는다: $prompt');
}

void main() {
  final session = HDGameSession();
  final flow = HDTitleFlow();
  final engine = HDScriptEngine();

  Future<void> bindUi(ScriptedUi ui) async {
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await session.init();
    session.resetToTitle();
  }

  tearDown(HDHosts().reset);

  for (final (episode, destination) in const [
    (Episode.ep1, 'E1_CastleLore'),
    (Episode.ep2, 'E2_CastleLore'),
    (Episode.ep3, 'E3_Menace'),
  ]) {
    test('제${episode.number}부의 자동 생성 미리보기와 게임 시작', () async {
      var previews = 0;
      String? previewName;
      late List<int> previewStats;
      final ui = _AutomaticCreationUi((items) {
        final prompt = items.first;
        if (prompt == '캐릭터 생성 방법을 고르십시오') return 2;
        if (prompt == '자동으로 만든 캐릭터') {
          expect(session.party.world.member(Seat.protagonist), isNull);
          final sheet = flow.creationStatus!;
          final name = LoreMessages.revealNames(sheet.highlightTitle);
          expect(name, isNot(previewName));
          expect(nameWidth(name), inInclusiveRange(1, maxNameWidth));
          previewName = name;
          previewStats = [
            for (final stat in [...sheet.primaryStats, ...sheet.secondaryStats])
              stat.value,
          ];
          // 한 번 다시 만든 뒤에 미리보기의 주인공을 확정한다.
          return ++previews == 1 ? 2 : 1;
        }
        if (episode == Episode.ep1 &&
            (prompt.startsWith('동행할 용사') || prompt.contains('일행에 참석'))) {
          return 1;
        }
        throw StateError('예상 밖의 생성 메뉴: $prompt');
      });
      await bindUi(ui);

      await flow.startEpisode(episode.number);

      expect(ui.episodeTitles, [episode.number]);
      expect(ui.menus.first.first, '캐릭터 생성 방법을 고르십시오');
      expect(previews, 2);
      expect(flow.creationStatus, isNull);
      expect(engine.pendingNavigation?.path, destination);
      final world = session.party.world;
      final hero = world.member(Seat.protagonist)!;
      expect(world.episode, episode);
      expect(hero.name, isNotEmpty);
      expect(hero.nameKey, isNull);
      expect(hero.name, previewName);
      expect(hero.abilities, previewStats);
      expect(
        world.seats.skip(1).whereType<Member>(),
        hasLength(episode == Episode.ep1 ? 4 : 0),
      );
    });
  }

  test('자동 생성을 취소하고 방법 선택에서 닫으면 타이틀로 돌아간다', () async {
    var modePrompts = 0;
    await bindUi(
      _AutomaticCreationUi((items) {
        switch (items.first) {
          case '캐릭터 생성 방법을 고르십시오':
            expect(flow.creationStatus, isNull);
            return ++modePrompts == 1 ? 2 : 0;
          case '자동으로 만든 캐릭터':
            return 0;
          default:
            throw StateError('예상 밖의 생성 메뉴: ${items.first}');
        }
      }),
    );
    final previousSessionId = session.sessionId;

    await flow.startEpisode(1);

    expect(modePrompts, 2);
    expect(session.screenMode, HDScreenMode.title);
    expect(session.sessionId, previousSessionId);
    expect(flow.creationStatus, isNull);
    expect(session.party.world.member(Seat.protagonist), isNull);
    expect(engine.pendingNavigation, isNull);
  });
}
