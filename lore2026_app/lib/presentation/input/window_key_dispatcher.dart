import 'package:flutter/services.dart';
import 'input_mode.dart';

import '../../application/window_manager.dart';
import '../../domain/window/episode_title_window.dart';
import '../../domain/window/game_window.dart';
import '../../domain/window/letter_window_data.dart';
import '../../domain/window/map_overview_window_data.dart';
import '../../domain/window/scenery_window_data.dart';
import '../../domain/window/message_window_data.dart';
import '../../domain/window/point_allocation_window_data.dart';
import '../../domain/window/selection_window_data.dart';

/// Per-type key dispatch for the overlay window stack.
///
/// Window data classes (in `domain/window/`) used to own their own
/// `handleInput`, which coupled the domain model to Flutter's [KeyEvent].
/// The stack itself (`HDWindowManager`) then carried the routing, which
/// coupled `application/` to `presentation/`. Both concerns now meet
/// here: the dispatcher looks at the runtime type of the topmost visible
/// window and calls the matching domain method (`close`, `moveCursor`, …).
class HDWindowKeyDispatcher {
  static final HDWindowKeyDispatcher _instance =
      HDWindowKeyDispatcher._internal();
  factory HDWindowKeyDispatcher() => _instance;
  HDWindowKeyDispatcher._internal();

  /// Routes [key] through the visible windows and handles the fallback close.
  /// Centered menus leave system shortcuts unhandled before routing can continue.
  bool handleInput(LogicalKeyboardKey key) {
    final manager = HDWindowManager();
    final windows = manager.windows;
    final keyboard = HardwareKeyboard.instance;
    for (int i = windows.length - 1; i >= 0; i--) {
      final window = windows[i];
      if (!window.isVisible) continue;
      if (window is HDSelectionWindow &&
          window.centered &&
          (keyboard.isAltPressed ||
              keyboard.isMetaPressed ||
              keyboard.isControlPressed)) {
        return false;
      }
      if (_dispatch(window, key)) return true;
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyQ) {
      manager.hideTopWindow();
    }
    return true;
  }

  bool _dispatch(HDWindow window, LogicalKeyboardKey key) {
    if (window is HDEpisodeTitleWindow) {
      final keyboard = HardwareKeyboard.instance;
      if (isModifierKey(key) ||
          keyboard.isAltPressed ||
          keyboard.isMetaPressed ||
          keyboard.isControlPressed) {
        return true;
      }
      window.advance();
      return true;
    }
    if (window is HDMessageWindow) return _handleMessage(window, key);
    if (window is HDMapOverviewWindow) {
      if (window.places?.isNotEmpty == true) {
        if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
          window.select(window.selected - 1);
          return true;
        }
        if (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.keyS) {
          window.select(window.selected + 1);
          return true;
        }
      }
      window.close();
      return true;
    }
    if (window is HDLetterWindow) {
      // 편지 — 흘러 올라오는 중이면 첫 키는 끝으로 건너뛰고, 그다음 키가 닫는다.
      if (window.mode == HDLetterMode.credits && !window.walking) {
        window.startWalking(); // 번개가 멎고 제작자가 걸어 내려간다
      } else {
        window.settled ? window.close() : window.skip();
      }
      return true;
    }
    if (window is HDSceneryWindow) {
      // 크리스탈 볼의 풍경도 아무 키나 누르면 닫힌다.
      window.close();
      return true;
    }
    if (window is HDPointAllocationWindow) {
      return _handlePointAllocation(window, key);
    }
    if (window is HDSelectionWindow) return _handleSelection(window, key);
    return false;
  }

  bool _handlePointAllocation(
    HDPointAllocationWindow window,
    LogicalKeyboardKey key,
  ) {
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      window.moveCursor(-1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      window.moveCursor(1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      window.adjust(-1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      window.adjust(1);
      return true;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.keyE) {
      window.confirm();
      return true;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyQ) {
      window.cancel();
      return true;
    }
    return false;
  }

  bool _handleMessage(HDMessageWindow window, LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.keyE ||
        key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.keyQ) {
      window.close();
      return true;
    }
    return false;
  }

  bool _handleSelection(HDSelectionWindow window, LogicalKeyboardKey key) {
    if (window.centered) {
      final padDigit = key.keyId - LogicalKeyboardKey.numpad0.keyId;
      final digit = padDigit >= 1 && padDigit <= 9
          ? padDigit
          : int.tryParse(key.keyLabel);
      if (digit != null && window.isChoiceEnabled(digit)) {
        window.confirm(digit);
        return true;
      }
      if (key == LogicalKeyboardKey.numpadEnter) {
        window.confirm();
        return true;
      }
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      window.moveCursor(-1);
      return true;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.keyS) {
      window.moveCursor(1);
      return true;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.keyE) {
      window.confirm();
      return true;
    } else if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.keyQ) {
      window.cancel();
      return true;
    }
    return false;
  }
}
