import 'dart:async';
import '../language_text.dart';
import 'dart:math' as math;

import 'package:bonfire/bonfire.dart' hide Timer;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/dev/dev_mode.dart';
import '../../hd_game_main.dart';
import '../input/virtual_input_state.dart';

class HDBottomControlPanel extends StatefulWidget {
  const HDBottomControlPanel({super.key, this.stacked = false});

  final bool stacked;

  static bool get isSupported =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  State<HDBottomControlPanel> createState() => _HDBottomControlPanelState();
}

class _HDBottomControlPanelState extends State<HDBottomControlPanel> {
  Timer? _longPressTimer;
  int? _directionPointer;
  int? _actionPointer;
  JoystickMoveDirectional _currentDir = JoystickMoveDirectional.IDLE;

  void _startDirection(
    PointerDownEvent event,
    JoystickMoveDirectional dir,
    LogicalKeyboardKey key,
  ) {
    if (event.buttons != kPrimaryButton || _directionPointer != null) return;
    _directionPointer = event.pointer;
    setState(() {
      _currentDir = dir;
    });
    HDVirtualInputState().direction = dir;
    // 짧은 터치도 키보드와 같은 입력 경로에 남겨 다음 프레임에 한 칸 움직인다.
    final game = HDGameMain();
    game.processKey(key);
    _longPressTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (game.currentInputMode != HDInputMode.map) game.processKey(key);
    });
  }

  void _stopDirection(PointerEvent event) {
    if (event.pointer != _directionPointer) return;
    _directionPointer = null;
    setState(() {
      _currentDir = JoystickMoveDirectional.IDLE;
    });
    HDVirtualInputState().direction = JoystickMoveDirectional.IDLE;
    _longPressTimer?.cancel();
  }

  void _releaseAction(PointerEvent event) {
    if (event.pointer != _actionPointer) return;
    _actionPointer = null;
    HDVirtualInputState().actionPressed = false;
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    final input = HDVirtualInputState();
    if (_directionPointer != null) {
      input.direction = JoystickMoveDirectional.IDLE;
    }
    if (_actionPointer != null) input.actionPressed = false;
    super.dispose();
  }

  Widget _buildDirBtn(
    IconData icon,
    JoystickMoveDirectional dir,
    LogicalKeyboardKey key,
  ) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _startDirection(event, dir, key),
      onPointerUp: _stopDirection,
      onPointerCancel: _stopDirection,
      child: Container(
        width: 78, // 60 * 1.3
        height: 78,
        decoration: BoxDecoration(
          color: _currentDir == dir ? Colors.white30 : Colors.white12,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(icon, color: Colors.white, size: 47), // 36 * 1.3
      ),
    );
  }

  Widget _buildActionBtn(
    String label,
    LogicalKeyboardKey key, {
    bool isPrimary = false,
  }) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (event.buttons != kPrimaryButton) return;
        if (isPrimary) {
          if (_actionPointer != null) return;
          _actionPointer = event.pointer;
          HDVirtualInputState().actionPressed = true;
        }
        HDGameMain().processKey(key);
      },
      onPointerUp: isPrimary ? _releaseAction : null,
      onPointerCancel: isPrimary ? _releaseAction : null,
      child: Container(
        width: isPrimary ? 104 : 83, // 80 -> 104, 64 -> 83
        height: isPrimary ? 104 : 83,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isPrimary
              ? Colors.blue.withValues(alpha: 0.6)
              : Colors.white12,
          shape: BoxShape.circle,
        ),
        child: HDText(
          label,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: isPrimary ? 26 : 21, // 20 -> 26, 16 -> 21
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!HDBottomControlPanel.isSupported) {
      return const SizedBox.shrink();
    }

    final stacked = widget.stacked;

    return Container(
      width: double.infinity,
      color: const Color(0xFF1E1E1E),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Padding(
            padding: stacked
                ? const EdgeInsets.all(12)
                : EdgeInsets.fromLTRB(
                    24,
                    16,
                    24,
                    16 + MediaQuery.paddingOf(context).bottom,
                  ),
            child: SizedBox(
              height: stacked ? null : 234,
              child: LayoutBuilder(
                builder: (context, constraints) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: stacked
                        ? null
                        : math.max(494.0, constraints.maxWidth),
                    child: Flex(
                      direction: stacked ? Axis.vertical : Axis.horizontal,
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_buildDirectionPad(), _buildActionButtons()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDirectionPad() {
    return SizedBox(
      width: 234,
      height: 192,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 78,
            child: _buildDirBtn(
              Icons.arrow_drop_up,
              JoystickMoveDirectional.MOVE_UP,
              LogicalKeyboardKey.arrowUp,
            ),
          ),
          Positioned(
            bottom: 0,
            left: 78,
            child: _buildDirBtn(
              Icons.arrow_drop_down,
              JoystickMoveDirectional.MOVE_DOWN,
              LogicalKeyboardKey.arrowDown,
            ),
          ),
          Positioned(
            top: 57,
            left: 0,
            child: _buildDirBtn(
              Icons.arrow_left,
              JoystickMoveDirectional.MOVE_LEFT,
              LogicalKeyboardKey.arrowLeft,
            ),
          ),
          Positioned(
            top: 57,
            right: 0,
            child: _buildDirBtn(
              Icons.arrow_right,
              JoystickMoveDirectional.MOVE_RIGHT,
              LogicalKeyboardKey.arrowRight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final game = HDGameMain();
    return SizedBox(
      width: 221,
      height: 195,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: ListenableBuilder(
              listenable: game,
              builder: (context, _) {
                if (!HDDevMode().enabled || game.map == null) {
                  return const SizedBox.shrink();
                }
                return Tooltip(
                  message: displayText('개발자 페이지 (Tab)'),
                  child: TextButton(
                    onPressed: () {
                      // 대화 중에는 Tab이 대사를 넘기므로 필드에서만 전달한다.
                      if (game.currentInputMode == HDInputMode.map) {
                        game.processKey(LogicalKeyboardKey.tab);
                      }
                    },
                    style: TextButton.styleFrom(
                      fixedSize: const Size.square(72),
                      padding: EdgeInsets.zero,
                      backgroundColor: Colors.white12,
                      foregroundColor: Colors.white,
                      shape: const CircleBorder(),
                      textStyle: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    child: const HDText('DEV'),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: 78,
            left: 0,
            child: _buildActionBtn('ESC', LogicalKeyboardKey.escape),
          ),
          Positioned(
            bottom: 13,
            right: 0,
            child: _buildActionBtn(
              'OK',
              LogicalKeyboardKey.enter,
              isPrimary: true,
            ),
          ),
        ],
      ),
    );
  }
}
