import 'dart:async';
import 'game_window.dart';

/// Interactive point-distribution window (e.g. allocating 40 free points
/// across 민첩성 · 정확성 · 행운 during character creation).
///
/// Up/Down selects a stat, Left/Right adjusts its value within [minValue]..[cap]
/// while staying within [totalPoints], Enter confirms once [remaining] == 0,
/// and Esc cancels (completing with `null`).
class HDPointAllocationWindow extends HDWindow {
  final String _title;
  final List<String> _labels;
  final String Function()? localizedTitle;
  final List<String> Function()? localizedLabels;
  String get title => localizedTitle?.call() ?? _title;
  List<String> get labels => localizedLabels?.call() ?? _labels;
  final int totalPoints;
  final List<int> caps;
  final List<int> minValues;
  final List<int> values;
  int selectedIndex = 0;

  final Completer<List<int>?> _completer = Completer<List<int>?>();

  Future<List<int>?> get result => _completer.future;

  HDPointAllocationWindow({
    required String title,
    required List<String> labels,
    this.localizedTitle,
    this.localizedLabels,
    required this.totalPoints,
    int? cap,
    List<int>? caps,
    int minValue = 0,
    List<int>? minValues,
    List<int>? initialValues,
    int? x,
    int? y,
    int? w,
    int? h,
  }) : _title = title,
       _labels = labels,
       caps = caps != null && caps.length == labels.length
           ? List<int>.unmodifiable(caps)
           : List<int>.filled(labels.length, cap ?? totalPoints),
       minValues = minValues != null && minValues.length == labels.length
           ? List<int>.unmodifiable(minValues)
           : List<int>.filled(labels.length, minValue),
       values = initialValues != null && initialValues.length == labels.length
           ? List<int>.of(initialValues)
           : (minValues != null && minValues.length == labels.length
                 ? List<int>.of(minValues)
                 : List<int>.filled(labels.length, minValue)) {
    this.x = x ?? 40;
    this.y = y ?? 252;
    this.w = w ?? 720;
    this.h = h ?? (96 + labels.length * 36);
    isVisible = true;
  }

  int get allocated => values.fold<int>(0, (a, b) => a + b);
  int get remaining => totalPoints - allocated;
  bool get canConfirm => remaining == 0;

  bool canDecrease(int index) =>
      index >= 0 && index < values.length && values[index] > minValues[index];

  bool canIncrease(int index) =>
      index >= 0 &&
      index < values.length &&
      values[index] < caps[index] &&
      remaining > 0;

  void moveCursor(int delta) {
    if (labels.isEmpty) return;
    selectedIndex = (selectedIndex + delta) % labels.length;
    if (selectedIndex < 0) selectedIndex += labels.length;
    notifyListeners();
  }

  void selectIndex(int index) {
    if (index < 0 || index >= labels.length || index == selectedIndex) return;
    selectedIndex = index;
    notifyListeners();
  }

  void adjust(int delta, {int? index}) {
    final i = index ?? selectedIndex;
    if (i < 0 || i >= values.length) return;
    selectedIndex = i;
    if (delta > 0 && canIncrease(i)) {
      values[i] += 1;
      notifyListeners();
    } else if (delta < 0 && canDecrease(i)) {
      values[i] -= 1;
      notifyListeners();
    }
  }

  void confirm() {
    if (_completer.isCompleted || !canConfirm) return;
    _completer.complete(List<int>.unmodifiable(values));
  }

  void cancel() {
    if (_completer.isCompleted) return;
    _completer.complete(null);
  }

  @override
  void hide() {
    cancel();
    super.hide();
  }
}
