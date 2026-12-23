import 'dart:async';
import 'dart:math' as math;
import 'game_window.dart';

class HDSelectionWindow extends HDWindow {
  final List<String> _choices;
  final List<String> Function()? localizedChoices;
  List<String> get choices => localizedChoices?.call() ?? _choices;
  final bool centered;
  int selectedIndex;
  final int enabledCount;
  final List<int> _selectableIndices;
  final Completer<int> _completer = Completer<int>();

  final int maxVisibleItems;
  int displayStartIndex = 1;

  Future<int> get result => _completer.future;

  HDSelectionWindow({
    required List<String> choices,
    this.localizedChoices,
    this.centered = false,
    this.selectedIndex = 1,
    this.maxVisibleItems = 6,
    int enabledCount = -1,
    Set<int> disabledChoices = const {},
    int? x,
    int? y,
  }) : _choices = choices,
       enabledCount = enabledCount == -1 ? choices.length - 1 : enabledCount,
       _selectableIndices = [
         for (var i = 1; i < choices.length; i++)
           if ((enabledCount == -1 || i <= enabledCount) &&
               !disabledChoices.contains(i))
             i,
       ] {
    if (!isChoiceEnabled(selectedIndex)) {
      selectedIndex = _selectableIndices.firstOrNull ?? 0;
    }
    this.x = x ?? 200;
    this.y = y ?? 100;
    w = 400;
    int displayCount = math.min(this.enabledCount, maxVisibleItems);
    // Fixed chrome: outer padding 16 + header ~36 (Korean bold + border + padding) + spacer 8 = ~60.
    // Each ListView row renders at ~33 (Korean fontSize-16 text or 16px icon + 4px vertical padding).
    h = 60 + (displayCount * 34);
    isVisible = true;
    _adjustDisplayWindow();
  }

  bool get hasMoreAbove => displayStartIndex > 1;
  bool get hasMoreBelow =>
      (displayStartIndex + maxVisibleItems - 1) < enabledCount;

  void _adjustDisplayWindow() {
    if (selectedIndex == 0) return;
    if (selectedIndex < displayStartIndex) {
      displayStartIndex = selectedIndex;
    } else if (selectedIndex >= displayStartIndex + maxVisibleItems) {
      displayStartIndex = selectedIndex - maxVisibleItems + 1;
    }
  }

  void moveCursor(int delta) {
    if (_selectableIndices.isEmpty) return;
    final current = _selectableIndices.indexOf(selectedIndex);
    selectedIndex =
        _selectableIndices[(current + delta) % _selectableIndices.length];
    _adjustDisplayWindow();
    notifyListeners();
  }

  bool isChoiceEnabled(int index) => _selectableIndices.contains(index);

  void confirm([int? index]) {
    final choice = index ?? selectedIndex;
    if (_completer.isCompleted || !isChoiceEnabled(choice)) return;
    _completer.complete(choice);
  }

  void cancel() {
    if (_completer.isCompleted) return;
    _completer.complete(0); // 0 is usually ESC/Cancel
  }

  @override
  void hide() {
    cancel();
    super.hide();
  }
}
