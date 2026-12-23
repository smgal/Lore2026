import 'dart:async';

import 'package:bonfire/bonfire.dart' show JoystickMoveDirectional;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../hd_game_main.dart' show HDGameMain, HDScreenMode;
import '../../application/battle_bridge/cm2_battle_adapter.dart';
import '../../application/dev/dev_mode.dart';
import '../../application/game_session.dart';
import '../../application/language_settings.dart';
import '../../application/window_manager.dart';
import '../host/flutter_ui_host.dart';
import '../screens/dev_page.dart';
import 'window_key_dispatcher.dart';
import '../../domain/window/point_allocation_window_data.dart';
import '../../domain/window/text_input_window_data.dart';
import 'input_mode.dart';
import 'virtual_input_state.dart';

/// Routes hardware/virtual key events to the right subsystem based on the
/// current [HDInputMode]. Holds no game state of its own — reads/mutates
/// [HDGameMain] directly. Will become the host for per-mode strategies once
/// menu/window state moves out of [HDGameMain].
class HDInputDispatcher {
  static final HDInputDispatcher _instance = HDInputDispatcher._internal();
  factory HDInputDispatcher() => _instance;

  bool _registered = false;

  HDInputDispatcher._internal();

  /// Hooks into [HardwareKeyboard]. Idempotent — safe to call multiple times.
  void registerGlobalHandler() {
    if (_registered) return;
    _registered = true;
    HardwareKeyboard.instance.addHandler((KeyEvent event) {
      if (event is KeyRepeatEvent) {
        if (event.logicalKey == LogicalKeyboardKey.f8) return true;
        if (HDGameSession().farSight != null) {
          if (_farSightDirection(event.logicalKey) != null) {
            return process(event.logicalKey);
          }
          return true;
        }
        final host = HDFlutterUiHost();
        if (host.readingAutoLog) {
          final key = event.logicalKey;
          if ((host.repeatingAutoLog && key == LogicalKeyboardKey.enter) ||
              key == LogicalKeyboardKey.arrowUp ||
              key == LogicalKeyboardKey.arrowDown) {
            return process(key);
          }
          return true;
        }
        final windows = HDWindowManager().windows;
        if (windows.isNotEmpty &&
            windows.last is HDPointAllocationWindow &&
            (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
                event.logicalKey == LogicalKeyboardKey.arrowRight ||
                event.logicalKey == LogicalKeyboardKey.keyA ||
                event.logicalKey == LogicalKeyboardKey.keyD)) {
          return process(event.logicalKey);
        }
        return false;
      }
      if (event is! KeyDownEvent) return false;
      return process(event.logicalKey);
    });
  }

  bool process(LogicalKeyboardKey key) {
    // Handle before dialogue, battle, windows and field input. F8 must never
    // dismiss a key wait or act as a selection/field command.
    if (key == LogicalKeyboardKey.f8) {
      if (HDDevMode().enabled) {
        unawaited(
          HDLanguageSettings().cycle(
            backwards: HardwareKeyboard.instance.isShiftPressed,
          ),
        );
      }
      return true;
    }
    final session = HDGameSession();
    if (session.farSight != null) {
      final delta = _farSightDirection(key);
      if (delta != null) {
        session.moveFarSight(delta.$1, delta.$2);
      } else if (const [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.keyE,
        LogicalKeyboardKey.keyQ,
      ].contains(key)) {
        HDVirtualInputState().resetMapInput();
        session.closeFarSight();
      }
      return true;
    }
    if (DevPage.isOpen) {
      if (key == LogicalKeyboardKey.tab || key == LogicalKeyboardKey.escape) {
        DevPage.close();
        return true;
      }
      return false;
    }
    final host = HDFlutterUiHost();
    if (host.readingAutoLog) {
      if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
        host.scrollAutoLog(lines: -1);
      } else if (key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.keyS) {
        host.scrollAutoLog(lines: 1);
      } else if (key == LogicalKeyboardKey.pageUp ||
          key == LogicalKeyboardKey.pageDown) {
        host.scrollAutoLog(
          lines: key == LogicalKeyboardKey.pageUp
              ? -host.linesPerPage
              : host.linesPerPage,
        );
      } else if (key == LogicalKeyboardKey.end) {
        host.scrollAutoLog(latest: true);
      } else if (key == LogicalKeyboardKey.escape ||
          key == LogicalKeyboardKey.keyQ) {
        host.closeAutoPage(proceed: false);
      } else if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.keyE) {
        host.closeAutoPage(proceed: true);
      }
      return true;
    }
    final battle = HDCm2BattleAdapter();
    if (battle.enemyPicker != null) {
      return _handleEnemyPicker(key, battle);
    }

    final game = HDGameMain();
    final mode = game.currentInputMode;

    if (mode == HDInputMode.window) return _handleWindow(key);
    if (mode == HDInputMode.menu) return _handleMenu(key, game);
    if (mode == HDInputMode.dialogue) return _handleDialogue(key, game);
    if (mode == HDInputMode.map) return _handleMap(key, game);
    return false;
  }

  (int, int)? _farSightDirection(LogicalKeyboardKey key) => switch (key) {
    LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.keyW => (0, -1),
    LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.keyS => (0, 1),
    LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.keyA => (-1, 0),
    LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.keyD => (1, 0),
    _ => null,
  };

  bool _handleEnemyPicker(LogicalKeyboardKey key, HDCm2BattleAdapter battle) {
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      battle.moveEnemyPicker(-1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      battle.moveEnemyPicker(1);
      return true;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.keyE ||
        key == LogicalKeyboardKey.space) {
      battle.confirmEnemyPicker();
      return true;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyQ) {
      battle.cancelEnemyPicker();
      return true;
    }
    return true;
  }

  bool _handleWindow(LogicalKeyboardKey key) {
    // A text field is on top: let the keys through to it. Everything
    // else in window mode is swallowed here, and a swallowed Backspace
    // or Enter never reaches the field.
    final windows = HDWindowManager().windows;
    if (windows.isNotEmpty && windows.last is HDTextInputWindow) {
      if (key == LogicalKeyboardKey.escape) {
        (windows.last as HDTextInputWindow).cancel();
        return true;
      }
      return false;
    }

    return HDWindowKeyDispatcher().handleInput(key);
  }

  bool _handleMenu(LogicalKeyboardKey key, HDGameMain game) {
    final menu = game.activeMenu!;
    if (game.screenMode == HDScreenMode.title) {
      final keyboard = HardwareKeyboard.instance;
      if (keyboard.isControlPressed ||
          keyboard.isAltPressed ||
          keyboard.isMetaPressed) {
        return false;
      }
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyQ) {
        return true;
      }
      final padDigit = key.keyId - LogicalKeyboardKey.numpad0.keyId;
      final digit = padDigit >= 1 && padDigit <= 9
          ? padDigit
          : int.tryParse(key.keyLabel);
      if (digit != null && digit >= 1 && digit <= menu.enabledCount) {
        game.chooseMenu(menu, digit);
        return true;
      }
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      menu.selectedIndex--;
      if (menu.selectedIndex < 1) menu.selectedIndex = menu.enabledCount;
      game.refresh();
      return true;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.keyS) {
      menu.selectedIndex++;
      if (menu.selectedIndex > menu.enabledCount) menu.selectedIndex = 1;
      game.refresh();
      return true;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.keyE ||
        key == LogicalKeyboardKey.space) {
      game.chooseMenu(menu, menu.selectedIndex);
      return true;
    } else if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.keyQ) {
      game.chooseMenu(menu, 0);
      return true;
    }
    return true; // Consume all keys while menu is active
  }

  bool _handleDialogue(LogicalKeyboardKey key, HDGameMain game) {
    final isDirectional =
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyW ||
        key == LogicalKeyboardKey.keyA ||
        key == LogicalKeyboardKey.keyS ||
        key == LogicalKeyboardKey.keyD;

    if ((!isDirectional || game.hasNextLine) && !isModifierKey(key)) {
      game.dismissKeyWait();
      return true;
    }
    return false;
  }

  bool _handleMap(LogicalKeyboardKey key, HDGameMain game) {
    // 짧게 누른 방향키를 적어 둔다 — 주인공 그림은 화면마다 「눌려 있는가」만 본다.
    // 키는 그대로 흘려보내서(false) 길게 누를 때의 처리는 예전과 같다.
    final step = switch (key) {
      LogicalKeyboardKey.arrowUp => JoystickMoveDirectional.MOVE_UP,
      LogicalKeyboardKey.arrowDown => JoystickMoveDirectional.MOVE_DOWN,
      LogicalKeyboardKey.arrowLeft => JoystickMoveDirectional.MOVE_LEFT,
      LogicalKeyboardKey.arrowRight => JoystickMoveDirectional.MOVE_RIGHT,
      _ => null,
    };
    if (!game.isScriptRunning) {
      if (step != null) HDVirtualInputState().tapStep(step);
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        HDVirtualInputState().tapAction();
      }
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.space) {
      game.showMainMenu();
      return true;
    }

    // 본 게임 필드 단축키 — 원작 3부 10종(P/V/I/Q/C/E/W/R/U/G) + F1~F4.
    // OS/브라우저 조합키가 아닐 때만 소비한다.
    final keyboard = HardwareKeyboard.instance;
    if (game.screenMode == HDScreenMode.inGame &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isMetaPressed) {
      if (key == LogicalKeyboardKey.tab &&
          HDDevMode().enabled &&
          game.map != null &&
          !game.isScriptRunning &&
          !game.party.isMoving &&
          !HDCm2BattleAdapter().isBattleActive) {
        DevPage.open();
        return true;
      }
      if (key == LogicalKeyboardKey.backspace &&
          (kDebugMode || HDDevMode().enabled) &&
          game.map != null &&
          !game.isScriptRunning) {
        return HDFlutterUiHost().cyclePlayerAppearancePreview(
          reset: keyboard.isShiftPressed,
        );
      }
      if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.f1) {
        game.showPartyOverview();
        return true;
      }
      if (key == LogicalKeyboardKey.keyI || key == LogicalKeyboardKey.f2) {
        game.openOrToggleInventory();
        return true;
      }
      if (key == LogicalKeyboardKey.keyV || key == LogicalKeyboardKey.f3) {
        game.cycleCharacterStatus();
        return true;
      }
      if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.f4) {
        game.toggleHealthStatus();
        return true;
      }
      if (key == LogicalKeyboardKey.keyC || key == LogicalKeyboardKey.keyU) {
        game.openAbilityMenu();
        return true;
      }
      if (key == LogicalKeyboardKey.keyE) {
        game.openEspMenu();
        return true;
      }
      if (key == LogicalKeyboardKey.keyW) {
        game.openEquipmentMenu();
        return true;
      }
      if (key == LogicalKeyboardKey.keyR) {
        game.openRestMenu();
        return true;
      }
      if (key == LogicalKeyboardKey.keyG) {
        game.openGameOptionMenu();
        return true;
      }
    }

    // Test time control keys
    // Debug time keys: dawn · dusk · noon · midnight.
    final (int, int)? jump = switch (key) {
      LogicalKeyboardKey.insert => (5, 59),
      LogicalKeyboardKey.delete => (18, 9),
      LogicalKeyboardKey.home => (12, 0),
      LogicalKeyboardKey.end => (0, 0),
      _ => null,
    };
    if (jump != null && kDebugMode) {
      game.party.world.calendar
        ..hour = jump.$1
        ..minute = jump.$2;
      game.refresh();
      return true;
    }

    return false;
  }
}
