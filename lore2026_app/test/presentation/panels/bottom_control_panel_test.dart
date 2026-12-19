import 'package:flutter/services.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:bonfire/bonfire.dart' show JoystickMoveDirectional;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/presentation/input/virtual_input_state.dart';
import 'package:lore2026_app/presentation/panels/bottom_control_panel.dart';

void main() {
  testWidgets('맵 전환 전의 방향과 확인은 입구 앞에서 재사용하지 않는다', (tester) async {
    final game = HDGameMain();
    final session = HDGameSession();
    final input = HDVirtualInputState();
    const up = JoystickMoveDirectional.MOVE_UP;
    const idle = JoystickMoveDirectional.IDLE;
    addTearDown(() {
      input.direction = idle;
      input.actionPressed = false;
      input.resetMapInput();
      session.clearCurrentMap();
    });
    session.setNewMap(MapModel()..init(3, 3));
    await tester.pump();
    input.direction = up;
    input.actionPressed = true;
    game.processKey(LogicalKeyboardKey.arrowUp);
    game.processKey(LogicalKeyboardKey.enter);
    session.setNewMap(MapModel()..init(3, 3));
    await tester.pump();
    expect(input.takeDirection(idle), idle);
    expect(input.takeDirection(up), idle);
    expect(input.takeActionTap(), isFalse);

    await HDTileEventDispatcher().runExclusive(() async {
      game.processKey(LogicalKeyboardKey.arrowUp);
      game.processKey(LogicalKeyboardKey.enter);
    });
    expect(input.takeDirection(up), idle);
    expect(input.takeActionTap(), isFalse);

    input.direction = idle;
    input.actionPressed = false;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    expect(input.takeDirection(up), up);
    expect(input.takeDirection(up), up);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    expect(input.takeDirection(idle), idle);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(input.takeActionTap(), isTrue);
    expect(input.takeActionTap(), isFalse);
  });

  testWidgets(
    'portrait touch controls queue short taps and release held input',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 851);
      addTearDown(tester.view.reset);

      final input = HDVirtualInputState();
      addTearDown(input.clearTaps);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Align(child: HDBottomControlPanel())),
        ),
      );

      final up = find.byIcon(Icons.arrow_drop_up);
      await tester.tap(up);
      expect(input.direction, JoystickMoveDirectional.IDLE);
      expect(input.takeStepTap(), JoystickMoveDirectional.MOVE_UP);
      expect(input.takeStepTap(), isNull);

      final hold = await tester.startGesture(tester.getCenter(up));
      await tester.pump(const Duration(milliseconds: 200));
      expect(input.direction, JoystickMoveDirectional.MOVE_UP);
      await hold.cancel();
      expect(input.direction, JoystickMoveDirectional.IDLE);

      await tester.tap(find.text('OK'));
      expect(input.actionPressed, isFalse);
      expect(input.takeActionTap(), isTrue);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
