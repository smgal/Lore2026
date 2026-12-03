import 'package:bonfire/bonfire.dart' show JoystickMoveDirectional;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/presentation/game_layout.dart';
import 'package:lore2026_app/presentation/input/virtual_input_state.dart';
import 'package:lore2026_app/presentation/panels/bottom_control_panel.dart';

void main() {
  const gameKey = ValueKey('game');
  const aspectRatio = HDConfig.gameScreenWidth / HDConfig.gameScreenHeight;
  const app = MaterialApp(
    home: Scaffold(
      body: HDGameLayout(game: SizedBox.expand(key: gameKey)),
    ),
  );

  testWidgets(
    'rotating a phone moves controls beside the game and keeps them tappable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 851);
      addTearDown(tester.view.reset);

      final input = HDVirtualInputState();
      addTearDown(input.clearTaps);
      await tester.pumpWidget(app);

      final game = find.byKey(gameKey);
      final controls = find.byType(HDBottomControlPanel);
      final gameElement = tester.element(game);
      final portraitGame = tester.getRect(game);
      expect(portraitGame.size.aspectRatio, closeTo(aspectRatio, 0.001));
      expect(tester.getRect(controls).top, closeTo(portraitGame.bottom, 0.01));

      tester.view.physicalSize = const Size(667, 320);
      tester.view.padding = const FakeViewPadding(
        left: 24,
        right: 20,
        bottom: 12,
      );
      await tester.pump();

      final landscapeGame = tester.getRect(game);
      final landscapeControls = tester.getRect(controls);
      expect(tester.element(game), same(gameElement));
      expect(landscapeGame.size.aspectRatio, closeTo(aspectRatio, 0.001));
      expect(landscapeGame.left, greaterThanOrEqualTo(24));
      expect(
        landscapeGame.right,
        lessThanOrEqualTo(landscapeControls.left + 0.01),
      );
      expect(
        landscapeGame.center.dy,
        closeTo(landscapeControls.center.dy, 0.01),
      );
      expect(landscapeControls.right, closeTo(647, 0.01));
      expect(landscapeControls.bottom, closeTo(308, 0.01));

      await tester.tap(find.byIcon(Icons.arrow_drop_up));
      expect(input.takeStepTap(), JoystickMoveDirectional.MOVE_UP);
      await tester.tap(find.text('OK'));
      expect(input.takeActionTap(), isTrue);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('desktop fits the game to the window without touch controls', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 480);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app);

    expect(
      tester.getRect(find.byKey(gameKey)),
      const Rect.fromLTWH(0, 0, 800, 480),
    );
    expect(find.byIcon(Icons.arrow_drop_up), findsNothing);
    expect(find.text('OK'), findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));
}
