import 'package:lore2026_app/domain/console/localized_message.dart';
import 'dart:io';

import 'package:lore2026_app/application/ports/asset_source.dart';
import 'package:lore2026_app/application/ports/movement_host.dart';
import 'package:lore2026_app/application/ports/ui_host.dart';
import 'package:lore_world/lore_world.dart' show Member;

/// 앱의 `assets/` 를 디스크에서 그대로 읽는다 (시험은 앱 폴더에서 돈다).
class DiskAssets implements AssetSource {
  @override
  Future<String> loadString(String path) => File(path).readAsString();
}

/// 메뉴에 정해 둔 답을 넣는 가짜 화면.
///
/// [answer] 가 메뉴의 항목(0번은 물음)을 받아 고를 번호를 돌려준다. 낸 글은
/// [lines] 에, 물은 메뉴는 [menus] 에 쌓인다.
class ScriptedUi implements UiHost {
  ScriptedUi(this.answer, {this.name = '슴갈', this.allocatedPoints});

  final int Function(List<String> items) answer;
  final String name;
  final List<int>? allocatedPoints;

  final List<String> lines = [];
  final List<List<String>> menus = [];
  final List<String> centeredMenuTitles = [];

  /// 글을 색 표기 없이.
  List<String> get plainLines => [
    for (final l in lines) l.replaceAll(RegExp(r'@[0-9A-G@]'), ''),
  ];

  int _pick(List<String> items) {
    menus.add(items);
    final n = answer(items);
    if (n < 0 || n >= items.length) {
      throw StateError('no scripted answer in range for: ${items.first}');
    }
    return n;
  }

  @override
  bool get supportsInlineEnemyPicker => false;

  @override
  Future<int> showMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    bool clearLogs = true,
    List<HDLocalizedMessage>? localizedItems,
  }) async => _pick(items);

  @override
  Future<int> showWindowMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    Set<int> disabledChoices = const {},
    int? x,
    int? y,
    bool centered = false,
    int maxVisibleItems = 6,
    List<HDLocalizedMessage>? localizedItems,
  }) async {
    if (centered) centeredMenuTitles.add(items.first);
    final choice = _pick(items);
    if (disabledChoices.contains(choice)) {
      throw StateError('scripted answer is disabled for: ${items.first}');
    }
    return choice;
  }

  @override
  Future<void> showMessageWindow(String text, {int? x, int? y}) async =>
      lines.add(text);

  /// 글이 나올 때마다 부른다 — 장면 한가운데의 상태를 붙잡는 시험이 쓴다.
  void Function(String line)? onLine;

  @override
  Future<void> addLog(
    String message, {
    bool isDialogue = true,
    ConsoleLine kind = ConsoleLine.dialogue,
    bool paragraphBreakBefore = false,
    HDLocalizedMessage? localizedMessage,
  }) async {
    lines.add(message);
    onLine?.call(message);
  }

  @override
  Future<void> waitForAnyKey() async {}

  @override
  void clearLogs({bool keepResults = false}) {}

  @override
  void setHeader(String text, {HDLocalizedMessage? localizedMessage}) {}

  @override
  void beginNarrative() {}

  @override
  Future<void> endNarrative({
    String? summary,
    bool autoFlush = true,
    bool keepLogs = false,
  }) async {}

  @override
  HDInfoPaneMode infoPaneMode = HDInfoPaneMode.partyStatus;
  @override
  Member? beholderEyeCaster;
  int? infoPaneSeat;

  @override
  HDInventoryTab inventoryTab = HDInventoryTab.items;

  @override
  HDStatusPaneMode statusPaneMode = HDStatusPaneMode.overview;

  @override
  void showInfoPane(
    HDInfoPaneMode mode, {
    int? seat,
    HDInventoryTab? inventoryTab,
  }) {
    infoPaneMode = mode;
    if (mode != HDInfoPaneMode.beholderEye) beholderEyeCaster = null;
    infoPaneSeat = mode == HDInfoPaneMode.characterStatus ? seat : null;
    this.inventoryTab = mode == HDInfoPaneMode.inventory
        ? (inventoryTab ?? this.inventoryTab)
        : HDInventoryTab.items;
  }

  @override
  void showBeholderEye(int steps, Member caster) {
    beholderEyeCaster = caster;
    showInfoPane(HDInfoPaneMode.beholderEye);
  }

  @override
  void showStatusPane(HDStatusPaneMode mode) {
    statusPaneMode = mode;
  }

  @override
  void refresh() {}

  @override
  Future<void> preloadAssets() async {}

  @override
  Future<String?> askText(
    String prompt, {
    int maxLength = 8,
    String initial = '',
  }) async => name;

  @override
  Future<List<int>?> allocatePoints({
    required String title,
    required List<String> labels,
    required int totalPoints,
    int? cap,
    List<int>? caps,
    List<int>? minValues,
    List<int>? initialValues,
    int? x,
    int? y,
  }) async {
    if (allocatedPoints != null && allocatedPoints!.length == labels.length) {
      return List<int>.of(allocatedPoints!);
    }
    final n = labels.length;
    if (n == 0) return const [];
    final effectiveCaps = caps != null && caps.length == n
        ? caps
        : List<int>.filled(n, cap ?? totalPoints);
    final out = minValues != null && minValues.length == n
        ? List<int>.of(minValues)
        : List<int>.filled(n, 0);
    var left = totalPoints - out.fold<int>(0, (a, b) => a + b);
    for (var i = 0; i < n && left > 0; i++) {
      final room = effectiveCaps[i] - out[i];
      if (room <= 0) continue;
      final add = (left / (n - i)).ceil().clamp(0, room);
      out[i] += add;
      left -= add;
    }
    for (var i = 0; i < n && left > 0; i++) {
      final room = effectiveCaps[i] - out[i];
      if (room <= 0) continue;
      final add = left < room ? left : room;
      out[i] += add;
      left -= add;
    }
    return out;
  }

  @override
  Future<void> fade({required bool out, int milliseconds = 600}) async {}

  @override
  Future<void> flash({int milliseconds = 120}) async {}

  /// 편지 화면 — 문단을 글로 남긴다(색 표시는 [plainLines] 가 걷어 낸다).
  final List<({int color, int mode})> letters = [];

  @override
  Future<void> showLetter(
    List<String> paragraphs, {
    List<HDLocalizedMessage>? localizedParagraphs,
    int color = 15,
    int mode = 0,
    List<List<List<int>>?>? pictures,
  }) async {
    letters.add((color: color, mode: mode));
    letterPictures.add(pictures);
    lines.addAll(paragraphs);
  }

  final List<int> episodeTitles = [];
  final List<List<String>> openingLines = [];

  @override
  Future<bool> showEpisodeTitle(
    int episode,
    List<String> lines, {
    List<HDLocalizedMessage>? localizedLines,
  }) async {
    episodeTitles.add(episode);
    openingLines.add(lines);
    this.lines.addAll(lines);
    return true;
  }

  /// 편지마다 붙은 그림 (없으면 null).
  final List<List<List<List<int>>?>?> letterPictures = [];

  /// 지도 칸에 띄운 이름 목록 — 띄울 때마다 쌓는다(빈 목록은 걷은 것).
  final List<List<({String text, int color})>> nameLists = [];

  @override
  void showNameList(List<({String text, int color})> lines) => nameLists.add(lines);
}

/// 걷는 연출 없이 자리만 옮긴다.
class InstantMovement implements PartyMovementHost {
  InstantMovement(this.move);

  final void Function(int dx, int dy) move;

  @override
  Future<void> animatePartyMove(int dx, int dy) async => move(dx, dy);
}
