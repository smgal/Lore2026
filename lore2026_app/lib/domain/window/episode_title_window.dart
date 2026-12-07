import 'dart:async';

import 'game_window.dart';

enum TitlePhase { opening, creationIntro }

class HDEpisodeTitleWindow extends HDWindow {
  HDEpisodeTitleWindow(this.episode, this.lines) {
    isVisible = true;
  }

  final int episode;
  final List<String> lines;
  TitlePhase phase = TitlePhase.opening;
  final _finished = Completer<bool>();

  /// True after the final phase, false when the window was dismissed externally.
  Future<bool> get finished => _finished.future;

  void advance() {
    if (!isVisible || _finished.isCompleted) return;
    if (episode == 1 && phase == TitlePhase.opening) {
      phase = TitlePhase.creationIntro;
      notifyListeners();
    } else {
      _finished.complete(true);
      hide();
    }
  }

  @override
  void hide() {
    if (!_finished.isCompleted) _finished.complete(false);
    super.hide();
  }
}
