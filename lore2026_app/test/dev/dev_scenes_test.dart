import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_scenes.dart';
import 'package:lore2026_app/application/game_reload_exception.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../flow/fake_hosts.dart';

/// 개발자 모드의 장면 자료(`assets/dev/ep<N>.json`)를 실제로 건너뛰어 본다.
///
/// 장면마다:
/// * 적은 플래그 · 변수 이름이 그 편의 대본에 실제로 있는가 (오타는 조용히 꺼진 플래그가 된다)
/// * 동료 · 보조 일원 · 물건 열쇠가 있는가
/// * 맵에 들어서는 순간의 자리 · 플래그 · 변수 값이 장면 상태와 일치하는가
/// * 시작 연출을 마친 뒤 걸을 수 있는 칸에 서거나, 엔딩이면 제목 화면으로 돌아오는가
/// * `goal` 을 적었으면 그 칸(또는 그 옆 칸)까지 걸어서 닿는가
/// * 맵의 시작 스크립트가 모르는 이름을 만나지 않는가
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> logs;
  final original = debugPrint;

  setUp(() {
    logs = [];
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) logs.add(message);
    };
  });

  tearDown(() {
    debugPrint = original;
    HDHosts().reset();
  });

  final infos = jsonDecode(File('assets/maps/MapInfos.json').readAsStringSync()) as List;
  final mapNames = {
    for (final e in infos)
      if (e != null) e['name'] as String,
  };

  for (final episode in [1, 2, 3]) {
    final file = File('assets/dev/ep$episode.json');
    final book = DevSceneBook.parse(file.readAsStringSync());

    // 그 편의 대본이 쓰는 이름
    final scripts = [
      for (final f in Directory('assets/ep$episode').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.cm2')) f.readAsStringSync(),
    ].join('\n');
    final knownFlags = {
      for (final m in RegExp(r'Flag::(?:Set|IsSet|Reset)\("(\w+)"\)').allMatches(scripts)) m.group(1)!,
    };
    final knownVars = {
      for (final m in RegExp(r'Variable::(?:Set|Get|Add)\("(\w+)"').allMatches(scripts)) m.group(1)!,
    };

    test('제$episode부 장면 ${book.scenes.length}개 — 자료', () {
      final ids = <String>{};
      final problems = <String>[];
      final roster = rosterOf(Episode.fromNumber(episode)!);
      expect(book.episode, episode);
      expect(book.scenes, isNotEmpty);
      for (final s in book.scenes) {
        if (!ids.add(s.id)) problems.add('${s.id}: id 가 겹친다');
        if (!mapNames.contains(s.map)) problems.add('${s.id}: 맵 ${s.map} 이(가) MapInfos 에 없다');
        late DevSceneState st;
        try {
          st = book.resolve(s.id);
        } catch (e) {
          problems.add('${s.id}: $e');
          continue;
        }
        for (final raw in (s.raw['flags'] as List? ?? const []).cast<String>()) {
          final f = raw.startsWith('-') ? raw.substring(1) : raw;
          if (!knownFlags.contains(f)) problems.add('${s.id}: 플래그 $f 를 대본이 쓰지 않는다');
        }
        for (final v in (s.raw['vars'] as Map? ?? const {}).keys) {
          if (!knownVars.contains(v)) problems.add('${s.id}: 변수 $v 를 대본이 쓰지 않는다');
        }
        for (final k in st.party) {
          if (roster[k]?.seat != RosterSeat.companion) problems.add('${s.id}: 동료 $k 이(가) 명부에 없다');
        }
        final a = st.assistant;
        if (a != null && roster[a]?.seat != RosterSeat.assistant) {
          problems.add('${s.id}: 보조 일원 $a 이(가) 명부에 없다');
        }
        if (st.party.length > 4) problems.add('${s.id}: 동료가 넷보다 많다');
        for (final key in st.items.keys) {
          if (consumableByKey(key) == null && crystalByKey(key) == null && equipSlotOf(key) == null) {
            problems.add('${s.id}: 물건 $key 이(가) 없다');
          }
        }
        for (final v in st.vars.values) {
          if (v is String && DevSceneState.relative.firstMatch(v) == null) {
            problems.add('${s.id}: 변수 값 "$v" 을(를) 읽을 수 없다');
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('제$episode부 장면 ${book.scenes.length}개 — 건너뛰어 본다', () async {
      SharedPreferences.setMockInitialValues({});
      late DevScene target;
      Completer<void>? returnedToTitle;
      final ui = ScriptedUi((items) {
        final question = items.first;
        if (question == '또 다른 지식의 성전 3부작') {
          // 엔딩 뒤 제목 메뉴를 확인하고 테스트의 메뉴 흐름을 접는다.
          returnedToTitle?.complete();
          throw GameReloadException();
        }
        if (question == '[개발] 어느 편으로 갈까요?') return episode;
        if (question == '[개발] 제$episode부 — 장을 고르십시오') {
          return book.chapters.indexOf(target.chapter) + 1;
        }
        if (question == '[개발] ${target.chapter}') {
          return items.indexOf(target.label);
        }
        final attack = items.skip(1).toList().indexWhere((o) => o.contains('공격'));
        return attack >= 0 ? attack + 1 : 1;
      });
      final session = HDGameSession();
      final engine = HDScriptEngine();
      HDHosts().bind(
        ui: ui,
        movement: InstantMovement(session.party.move),
        assets: DiskAssets(),
      );
      await session.init();
      HDDevJump().forget();

      final failures = <String>[];
      for (final s in book.scenes) {
        target = s;
        final ending = s.raw['ending'] == true;
        returnedToTitle = ending ? Completer<void>() : null;
        logs.clear();
        ui.lines.clear();
        ({
          String? map,
          int episode,
          (int, int) at,
          Set<String> flags,
          Map<String, int> vars,
        })? initialState;

        // setPosition 알림에서 맵의 시작 연출이 바꾸기 전의 자리를 붙잡는다.
        void captureInitialState() {
          if (session.map == null || initialState != null) return;
          initialState = (
            map: session.mapInfo?.name,
            episode: session.episode,
            at: (session.party.x + 1, session.party.y + 1),
            flags: {
              for (final flag in session.gameOption.flags.entries)
                if (flag.value) flag.key,
            },
            vars: Map.of(session.gameOption.variables),
          );
        }

        try {
          await runZoned(
            () async {
              expect(await HDDevJump().pickAndJump(), isTrue);
              session.party.addListener(captureInitialState);
              try {
                await engine.executePendingNavigation().timeout(
                  const Duration(seconds: 30),
                );
              } finally {
                session.party.removeListener(captureInitialState);
              }
              if (ending) {
                await returnedToTitle!.future.timeout(const Duration(seconds: 5));
                expect(session.map, isNull);
                expect(
                  ui.plainLines.any((line) => line.contains('<< The End >>')),
                  isTrue,
                );
                if (s.id == '3-53') {
                  final prefs = await SharedPreferences.getInstance();
                  expect(prefs.getStringList('lore2026_endings'), contains('ep3:B'));
                }
              }
            },
            zoneSpecification: ZoneSpecification(
              print: (self, parent, zone, line) => logs.add(line),
            ),
          );
          final state = book.resolve(s.id);
          final actual = initialState;
          expect(actual, isNotNull, reason: '맵에 들어서는 순간을 관찰하지 못했다');
          final expectedAt = (s.at[0], s.at[1]);
          final expectedVars = _expectedVariables(state);
          expect(actual!.map, s.map);
          expect(actual.episode, episode);
          expect(actual.at, expectedAt);
          expect(actual.flags, state.flags);
          expect(actual.vars, expectedVars);
          if (!ending) {
            // Chamber와 Mephisto에서는 FLAG_MAP 입장 연출이 일행을 앞으로 보낸다.
            final settledAt = switch (s.id) {
              '1-57' => (25, 15),
              '2-39' => (25, 42),
              _ => expectedAt,
            };
            expect(session.mapInfo?.name, s.map);
            expect((session.party.x + 1, session.party.y + 1), settledAt);
            final options = session.gameOption;
            expect(state.flags.where((flag) => !options.flag(flag)), isEmpty);
            expect({
              for (final name in expectedVars.keys) name: options.variables[name],
            }, expectedVars);
          }
        } catch (e) {
          failures.add('${s.id}: $e');
          continue;
        }
        final bad = logs.where(
          (line) => line.contains('Unknown') ||
              line.contains('[cm2]') ||
              line.contains('ScriptEngine Error:'),
        );
        if (bad.isNotEmpty) failures.add('${s.id}: ${bad.take(2).join(' | ')}');
        if (ending) continue;

        final x = session.party.x, y = session.party.y;
        bool walkable(int cx, int cy) =>
            session.isInsideWalkRange(cx, cy) &&
            HDTileProperties.isUnitPassable(session.map!.getUnit(cx, cy));
        if (!walkable(x, y)) {
          failures.add('${s.id}: ${s.map} (${x + 1},${y + 1}) 에 설 수 없다 — 가까운 칸: ${_near(walkable, x, y)}');
          continue;
        }
        final goal = s.raw['goal'] as List?;
        if (goal != null) {
          final gx = (goal[0] as num).toInt() - 1, gy = (goal[1] as num).toInt() - 1;
          if (!_reaches(walkable, x, y, gx, gy)) {
            failures.add('${s.id}: (${x + 1},${y + 1}) 에서 goal (${gx + 1},${gy + 1}) 까지 걸어서 닿지 않는다');
          }
        }
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}

Map<String, int> _expectedVariables(DevSceneState state) {
  final date = LoreCalendar(
    year: state.time[0],
    month: state.time.elementAtOrNull(1) ?? 1,
    day: state.time.elementAtOrNull(2) ?? 1,
  );
  return state.vars.map((name, value) {
    if (value is int) return MapEntry(name, value);
    final [unit, offset] = (value as String).split('+');
    final later = date.copy()..advance(days: int.parse(offset));
    return MapEntry(
      name,
      switch (unit) {
        'day' => later.totalSeconds ~/ Duration.secondsPerDay,
        'year' => later.year,
        'month' => later.month,
        'date' => later.day,
        _ => throw StateError('알 수 없는 날짜 단위: $unit'),
      },
    );
  });
}

/// 가까운 걸을 수 있는 칸 다섯 (스크립트 좌표).
String _near(bool Function(int, int) ok, int x, int y) {
  final found = <String>[];
  for (var r = 1; r <= 6 && found.length < 5; r++) {
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        if (dx.abs() != r && dy.abs() != r) continue;
        if (ok(x + dx, y + dy)) found.add('(${x + dx + 1},${y + dy + 1})');
      }
    }
  }
  return found.take(5).join(' ');
}

/// (x,y) 에서 걸어서 (gx,gy) 나 그 옆 칸에 닿는가.
bool _reaches(bool Function(int, int) ok, int x, int y, int gx, int gy) {
  final seen = <int>{};
  final queue = Queue<(int, int)>()..add((x, y));
  seen.add(y * 10000 + x);
  while (queue.isNotEmpty) {
    final (cx, cy) = queue.removeFirst();
    if ((cx - gx).abs() + (cy - gy).abs() <= 1) return true;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = cx + dx, ny = cy + dy;
      if (!ok(nx, ny) || !seen.add(ny * 10000 + nx)) continue;
      queue.add((nx, ny));
    }
  }
  return false;
}
