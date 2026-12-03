import 'package:bonfire/bonfire.dart' show JoystickMoveDirectional;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/presentation/input/virtual_input_state.dart';
import 'package:lore2026_app/presentation/panels/bottom_control_panel.dart';

void main() {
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
