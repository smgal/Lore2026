import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/game_layout.dart';
import 'package:lore2026_app/presentation/screens/dev_page.dart';

import '../flow/fake_hosts.dart';

void main() {
  testWidgets('개발 모드 필드에서만 Tab으로 열고 마우스로 상태를 바꾼다', (tester) async {
    final game = HDGameMain();
    final session = HDGameSession();
    final dev = HDDevMode();
    HDHosts().bind(
      ui: ScriptedUi((_) => 0),
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    addTearDown(() {
      dev.enabled = false;
      dev.noEncounters = false;
      HDHosts().reset();
      session.gameOption.reset();
    });
    final book = (await tester.runAsync(() => HDDevJump().book(1)))!;
    await tester.runAsync(() => HDDevJump().book(2));
    await tester.runAsync(() => HDDevJump().book(3));
    session.party.world = HDDevJump.buildWorld(1, book.resolve('1-26'));
    session.setNewMap(MapModel()..init(20, 20));
    await tester.binding.setSurfaceSize(const Size(800, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(navigatorKey: DevPage.navigatorKey, home: const SizedBox()),
    );
    expect(game.processKey(LogicalKeyboardKey.tab), isFalse);
    dev.enabled = true;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(game.isScriptRunning, isTrue);
    expect(game.processKey(LogicalKeyboardKey.keyP), isFalse);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('1-5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(book.resolve('1-26').scene.label).first);
    await tester.pumpAndSettle();
    expect(find.text('장면 불러오기'), findsOneWidget);
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tap('제2부');
    expect(find.text('2-1'), findsOneWidget);
    await tap('2-2');
    expect(find.textContaining('2-09 '), findsOneWidget);
    expect(find.text('장면 불러오기'), findsNothing);
    await tap('제3부');
    await tap('결말 C');
    expect(find.textContaining('3-54 '), findsOneWidget);
    await tap('무작위 조우 끄기');
    expect(dev.noEncounters, isTrue);
    await tap('일행 전체');
    await tap('공중 부상');
    expect(session.party.world.buffs.canLevitate, isTrue);
    await tester.ensureVisible(find.text('드라코니안 말'));
    await tester.pumpAndSettle();
    for (final species in ['오크', '트롤', '코볼트', '드라코니안']) {
      final script = tester.getCenter(find.text('$species 글'));
      final speech = tester.getCenter(find.text('$species 말'));
      expect(script.dy, speech.dy);
      expect(script.dx, lessThan(speech.dx));
    }
    await tap('드라코니안 글');
    await tap('드라코니안 말');
    expect(find.text('가않감우 983으로?'), findsOneWidget);
    expect(find.text('이제, 앉을까!'), findsOneWidget);
    await tap('개인 상태');
    final hero = session.party.world.protagonist!;
    hero.poison = 3;
    await tap('완전 회복');
    expect(hero.poison, 0);
    await tester.tap(find.byTooltip('중독 증가'));
    await tester.pumpAndSettle();
    expect(hero.poison, 1);
    await tap('진행');
    expect(find.text('늪에서 에인션트 이블과 대화함'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'TEST_FLAG');
    await tester.pumpAndSettle();
    await tap('플래그 켜기');
    expect(session.gameOption.flag('TEST_FLAG'), isTrue);
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    expect(session.gameOption.flag('TEST_FLAG'), isFalse);
    await tap('변수');
    expect(find.text('악신의 봉인 장치에 배정된 값'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'TEST_VAR');
    await tester.pumpAndSettle();
    await tap('변수 추가');
    await tester.enterText(find.byType(TextField).last, '42');
    await tester.tap(find.byIcon(Icons.check).last);
    await tester.pumpAndSettle();
    expect(session.gameOption.variable('TEST_VAR'), 42);
    await tap('시간 · 시야');
    await tap('보름 밤');
    expect(session.party.world.calendar.day, 15);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(game.isScriptRunning, isFalse);
    expect(DevPage.isOpen, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(DevPage.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(DevPage.isOpen, isFalse);
  });

  testWidgets(
    '모바일 DEV 버튼으로 가로·세로 화면에서 개발자 페이지를 연다',
    (tester) async {
      final game = HDGameMain();
      final session = HDGameSession();
      final dev = HDDevMode();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 851);
      HDHosts().bind(
        ui: ScriptedUi((_) => 0),
        movement: InstantMovement(session.party.move),
        assets: DiskAssets(),
      );
      addTearDown(() {
        tester.view.reset();
        dev.enabled = false;
        session.party.isMoving = false;
        session.clearCurrentMap();
        session.setScreenMode(HDScreenMode.title);
        HDHosts().reset();
      });
      final book = (await tester.runAsync(() => HDDevJump().book(1)))!;
      session.party.world = HDDevJump.buildWorld(1, book.resolve('1-26'));
      session.clearCurrentMap();
      session.setScreenMode(HDScreenMode.title);
      dev.enabled = true;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: DevPage.navigatorKey,
          home: const Scaffold(body: HDGameLayout(game: SizedBox.expand())),
        ),
      );

      final button = find.text('DEV');
      expect(button, findsNothing);
      dev.enabled = false;
      session.setNewMap(MapModel()..init(20, 20));
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      dev.enabled = true;
      game.refresh();
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);

      final dialogue = game.waitForAnyKey();
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(game.isWaitingForKey, isTrue);
      expect(DevPage.isOpen, isFalse);
      game.dismissKeyWait();
      await dialogue;

      session.party.isMoving = true;
      await tester.tap(button);
      expect(DevPage.isOpen, isFalse);
      session.party.isMoving = false;
      await HDTileEventDispatcher().runExclusive(() async {
        await tester.tap(button);
        expect(DevPage.isOpen, isFalse);
      });

      for (final size in [const Size(393, 851), const Size(851, 393)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(DevPage.isOpen, isTrue);
        expect(game.isScriptRunning, isTrue);
        await tester.tap(find.text('닫기  Tab'));
        await tester.pumpAndSettle();
        expect(DevPage.isOpen, isFalse);
        expect(game.isScriptRunning, isFalse);
        expect(button, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
