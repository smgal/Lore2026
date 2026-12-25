import 'dart:async';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/widgets.dart';
import 'package:lore_world/lore_world.dart' show Family, Member;
import 'package:lore_world_text/lore_world_text.dart' as wt;

import '../../application/game_session.dart';
import '../../application/language_settings.dart';
import '../../domain/console/localized_message.dart';
import '../../application/ports/movement_host.dart';
import '../../application/ports/ui_host.dart';
import '../../domain/console/console_log.dart';
import '../../hd_config.dart';
import '../../utils/hd_text_utils.dart';
import '../../domain/window/episode_title_window.dart';
import '../../domain/window/letter_window_data.dart';
import '../../domain/window/message_window_data.dart';
import '../../domain/window/point_allocation_window_data.dart';
import '../../domain/window/selection_window_data.dart';
import '../../domain/window/text_input_window_data.dart';
import '../../application/window_manager.dart';
import '../panels/player_sprite.dart';
import 'dialogue_names.dart';

/// One-shot menu request: a title row plus N selectable choices.
/// Lives in the host because it is purely a render/input artifact —
/// domain code talks to [UiHost.showMenu] and never sees this type.
class HDMenu {
  final List<String> _items; // Index 0 is title, items 1+ are choices
  final List<HDLocalizedMessage>? localizedItems;
  List<String> get items {
    final settings = HDLanguageSettings();
    return [
      for (var index = 0; index < _items.length; index++)
        if (_items[index].startsWith('${HDLanguageSettings.menuHeading} '))
          settings.menuLabel
        else
          localizedItems == null
              ? _items[index]
              : settings.resolve(localizedItems![index]),
    ];
  }

  int selectedIndex;
  int enabledCount;
  final bool clearLogs;
  final Completer<int> _completer = Completer<int>();

  HDMenu(
    this._items, {
    this.localizedItems,
    int initialChoice = 1,
    int enabledCount = -1,
    this.clearLogs = true,
  }) : selectedIndex = initialChoice,
       enabledCount = (enabledCount == -1) ? _items.length - 1 : enabledCount;
}

/// Concrete [UiHost] backed by the 800×480 Flutter console panel.
///
/// Owns the console log, the active menu, and the "waiting for any key"
/// completer. Word-wrap of dialog lines (which uses [TextPainter]) happens
/// here, so the domain only sees raw `@X..@@` tagged strings — keeping the
/// option open to swap in a different host (headless tester, alternate
/// layout) without touching the domain.
class HDFlutterUiHost extends ChangeNotifier
    implements UiHost, PartyMovementHost, AutoBattleConsole {
  static final HDFlutterUiHost _instance = HDFlutterUiHost._internal();
  factory HDFlutterUiHost() => _instance;
  HDFlutterUiHost._internal();

  /// Bonfire game ref captured by the map viewport on `onReady`. Stays
  /// inside the presentation layer so application/script code never
  /// names a Bonfire/Flame type.
  BonfireGameInterface? _bonfireGame;
  BonfireGameInterface? get bonfireGame => _bonfireGame;
  void attachBonfireGame(BonfireGameInterface? game) {
    _bonfireGame = game;
  }

  bool cyclePlayerAppearancePreview({required bool reset}) {
    final player = _bonfireGame?.player;
    if (player is! HDPlayerSprite || !player.isMounted) return false;
    player.cycleAppearancePreview(reset: reset);
    return true;
  }

  // --- console wrap settings (view concerns; live with the Flutter host) ---
  static const int _maxLinesPerPage = HDConfig.maxLinesPerPage;
  static const int _maxProgressLines = HDConfig.maxProgressLines;
  // Padding (2 × 16) plus one glyph of slack: a line measured word by
  // word can still come out a hair wider than the panel draws it, and a
  // second wrap on screen pushes the page past the panel's bottom.
  static const double _consoleWidth = HDConfig.consoleWidth - 32.0 - 16.0;
  // **The font must be the one the panels draw with.** Measured in the
  // default font, a line came out shorter than DungGeunMo draws it, so
  // every line wrapped a second time on screen and the page overflowed.
  static const TextStyle _consoleStyle = TextStyle(
    fontFamily: 'DungGeunMo',
    fontFamilyFallback: HDConfig.scriptFonts,
    fontSize: HDConfig.consoleFontSize,
    height: HDConfig.consoleLineHeight,
  );

  /// 대화 창 한 쪽에 들어가는 줄 수. 머리글이 있으면 그만큼 줄어든다.
  ///
  /// `HDDialogPanel` 의 배치를 그대로 셈한다 — 위아래 여백 8 · 테두리 1 ·
  /// 아래 「계속하려면 누르십시오 ...」 줄과 그 위 간격 · 머리글 줄과 그 아래 간격.
  /// 머리글이 없으면 14줄, 한 줄짜리 머리글이 있으면 11줄이다.
  int get linesPerPage {
    const line = HDConfig.consoleFontSize * HDConfig.consoleLineHeight;
    var body =
        HDConfig.consoleHeight - 16 - 2 - (line + HDConfig.dialogFooterGap);
    if (header.isNotEmpty) {
      final headerLines = HDTextUtils.splitToRawLines(
        header,
        _consoleWidth,
        _consoleStyle,
      ).length;
      body -= headerLines * line + HDConfig.dialogSectionGap;
    }
    return (body / line).floor().clamp(1, _maxLinesPerPage);
  }

  // --- state ---
  final HDConsoleLog consoleLog = HDConsoleLog();
  HDMenu? _activeMenu;
  HDMenu? get activeMenu => _activeMenu;

  /// Dialogue header (top line of the dialog panel). Empty string means
  /// "no header" and the dialog panel reserves no space for it.
  String _header = '';
  HDLocalizedMessage? _localizedHeader;
  String get header => _localizedHeader == null
      ? _header
      : HDLanguageSettings().resolve(_localizedHeader!);

  /// True between [beginNarrative] and [endNarrative]. Holds the overlay
  /// open even when events briefly empty (page flush during a long
  /// dialogue, or a menu→message cycle that hasn't pushed events yet).
  bool _narrativeActive = false;
  bool get isNarrativeActive => _narrativeActive;

  /// True when the current [consoleLog.eventLines] were intentionally left on
  /// screen by `endNarrative` so they stay readable while
  /// walking until the next output replaces them.
  bool _logsPersistent = false;

  // 이동 중 보여 줄 결과만 모은다. 페이지를 넘겨도 보존한다.
  final _results = <HDConsoleLine>[];
  bool _needsRead = false;

  /// Active view in the tab-less bottom-left context pane (`288×160`).
  HDInfoPaneMode _infoPaneMode = HDInfoPaneMode.partyStatus;
  @override
  HDInfoPaneMode get infoPaneMode => _infoPaneMode;

  int _beholderEyeSteps = 0;
  int get beholderEyeSteps => _beholderEyeSteps;
  Member? _beholderEyeCaster;
  @override
  Member? get beholderEyeCaster => _beholderEyeCaster;

  @override
  void showBeholderEye(int steps, Member caster) {
    if (steps <= 0) return;
    _beholderEyeSteps = steps;
    _beholderEyeCaster = caster;
    if (_infoPaneMode == HDInfoPaneMode.beholderEye) {
      notifyListeners();
    } else {
      showInfoPane(HDInfoPaneMode.beholderEye);
    }
  }

  void advanceBeholderEye() {
    if (_beholderEyeSteps == 0) return;
    _beholderEyeSteps--;
    if (_beholderEyeSteps == 0) {
      showInfoPane(HDInfoPaneMode.partyStatus);
    } else {
      notifyListeners();
    }
  }

  /// Selected party seat (`0..5`) while [_infoPaneMode] is
  /// [HDInfoPaneMode.characterStatus], or `null` otherwise.
  int? _infoPaneSeat;
  int? get infoPaneSeat => _infoPaneSeat;

  /// Active tab inside [HDInfoPaneMode.inventory].
  HDInventoryTab _inventoryTab = HDInventoryTab.items;
  @override
  HDInventoryTab get inventoryTab => _inventoryTab;

  /// Active mode of the bottom-right 6-member status table (`512×160`).
  HDStatusPaneMode _statusPaneMode = HDStatusPaneMode.overview;
  @override
  HDStatusPaneMode get statusPaneMode => _statusPaneMode;

  @override
  void showInfoPane(
    HDInfoPaneMode mode, {
    int? seat,
    HDInventoryTab? inventoryTab,
  }) {
    if (mode == HDInfoPaneMode.beholderEye && _beholderEyeSteps == 0) return;
    final nextSeat = mode == HDInfoPaneMode.characterStatus ? seat : null;
    final nextTab = mode == HDInfoPaneMode.inventory
        ? (inventoryTab ?? _inventoryTab)
        : HDInventoryTab.items;
    if (_infoPaneMode == mode &&
        _infoPaneSeat == nextSeat &&
        _inventoryTab == nextTab &&
        mode != HDInfoPaneMode.characterStatus) {
      return;
    }
    _infoPaneMode = mode;
    if (mode != HDInfoPaneMode.beholderEye) {
      _beholderEyeSteps = 0;
      _beholderEyeCaster = null;
    }
    _infoPaneSeat = nextSeat;
    _inventoryTab = nextTab;
    if (nextSeat != null) {
      final world = HDGameSession().party.world;
      final member = world.member(nextSeat);
      if (member != null) {
        clearLogs();
        consoleLog.characterDetails = (
          name: wt.memberDisplayName(member, episode: world.episode),
          role: wt.classGenderName(member),
          abilities: {
            '체력': member.strength,
            '민첩': member.agility,
            '정신': member.mentality,
            '정확': member.accuracy,
            '집중': member.concentration,
            '행운': member.luck,
            '인내': member.endurance,
            '저항': member.resistance,
          },
          skills: {
            if (member.family == Family.fighter || member.family == Family.mage)
              for (var i = 0; i < 6; i++)
                wt.skillName(member, i, short: true): member.skills[i],
          },
        );
        _logsPersistent = true;
      }
    }
    notifyListeners();
  }

  @override
  void showStatusPane(HDStatusPaneMode mode) {
    if (_statusPaneMode == mode) return;
    _statusPaneMode = mode;
    notifyListeners();
  }

  Completer<void>? _keyWaitCompleter;
  bool get isWaitingForKey => _keyWaitCompleter != null;
  bool _hasNextLine = false;
  bool get hasNextLine => _hasNextLine;

  /// Stack-overlay model: base layer is the progress log; the overlay is
  /// shown when a narrative cycle is active OR a menu is up OR there are
  /// pending non-persistent event lines.
  HDConsoleViewMode get viewMode =>
      (_narrativeActive ||
          activeMenu != null ||
          (!_logsPersistent && consoleLog.eventLines.isNotEmpty))
      ? HDConsoleViewMode.overlay
      : HDConsoleViewMode.progress;

  @override
  bool get supportsInlineEnemyPicker => true;

  @override
  void notifyListeners() {
    Future.microtask(() {
      if (hasListeners) super.notifyListeners();
    });
  }

  final _autoLines = <HDConsoleLine>[];
  int _autoOffset = 0;
  bool _recording = false;
  bool _canContinue = false;
  Completer<bool>? _autoRead;
  bool get readingAutoLog => _autoRead != null;
  bool get repeatingAutoLog => readingAutoLog && _canContinue;

  @override
  void beginAutoLog() {
    clearLogs(keepResults: true);
    _autoLines.clear();
    _recording = true;
  }

  @override
  Future<bool> readAutoLog({required bool canContinue}) {
    _canContinue = canContinue;
    _autoRead = Completer<bool>();
    setHeader(canContinue
        ? '자동 전투   Enter·Space 다음 턴   Esc 직접 지휘   ↑↓ 기록'
        : '전투 기록   ↑↓ 스크롤   Enter·Space 확인');
    scrollAutoLog(latest: true);
    return _autoRead!.future;
  }

  void scrollAutoLog({int lines = 0, bool latest = false}) {
    final last = (_autoLines.length - linesPerPage).clamp(0, _autoLines.length);
    _autoOffset = latest ? last : (_autoOffset + lines).clamp(0, last);
    consoleLog.eventLines
      ..clear()
      ..addAll(_autoLines.skip(_autoOffset).take(linesPerPage));
    notifyListeners();
  }

  void closeAutoPage({required bool proceed}) {
    final pending = _autoRead;
    _autoRead = null;
    pending?.complete(proceed && _canContinue);
  }

  @override
  void endAutoLog() {
    _recording = false;
    _autoLines.clear();
    clearLogs(keepResults: true);
  }

  void _rememberResult(ConsoleLine kind, HDConsoleLine line) {
    if (kind == ConsoleLine.dialogue) return;
    _results.add(line);
    if (_results.length > _maxLinesPerPage) _results.removeAt(0);
  }

  HDLocalizedMessage _captureStatic(String text) =>
      HDLanguageSettings().captureStatic(text);

  List<HDConsoleLine> _wrapMessage(
    String text,
    HDLocalizedMessage? localized, {
    bool highlightNames = false,
  }) {
    final settings = HDLanguageSettings();
    final message = localized ?? _captureStatic(text);
    final wrapped = text.trim().isEmpty
        ? const <TextSpan>[]
        : HDTextUtils.splitToLines(text, _consoleWidth, _consoleStyle);
    final lines = wrapped.isEmpty ? const [TextSpan()] : wrapped;
    final names = highlightNames && wrapped.isNotEmpty
        ? dialogueNameRanges(text, lines, HDGameSession().party.world)
        : null;
    return [
      for (var index = 0; index < lines.length; index++)
        HDConsoleLine(
          HDTextUtils.spanToRaw(lines[index]),
          message: message,
          language: settings.selected.id,
          index: index,
          count: lines.length,
          highlightNames: highlightNames,
          names: names?[index] ?? const [],
        ),
    ];
  }

  List<HDConsoleLine> get displayDialogue => _renderLines(consoleLog.eventLines);
  List<String> get displayEvents =>
      displayDialogue.map((line) => line.raw).toList();
  bool get hasRelocalizedEvents => consoleLog.eventLines.any(
    (line) =>
        line.message != null &&
        line.language != HDLanguageSettings().selected.id,
  );
  List<String> get displayProgress {
    final lines = _renderLines(consoleLog.progressLines);
    return lines
        .skip((lines.length - _maxProgressLines).clamp(0, lines.length))
        .map((line) => line.raw)
        .toList();
  }

  final _rewrappedMessages = Expando<Map<HDLanguage, List<HDConsoleLine>>>();

  // The currently visible page keeps its message ranges even when a new
  // language has different line lengths. The pending script/key wait is
  // untouched. Adjacent ranges from the same message are rewrapped together.
  List<HDConsoleLine> _renderLines(List<HDConsoleLine> lines) {
    final settings = HDLanguageSettings();
    final result = <HDConsoleLine>[];
    for (var start = 0; start < lines.length;) {
      final first = lines[start];
      final message = first.message;
      if (message == null || first.language == settings.selected.id) {
        result.add(first);
        start++;
        continue;
      }
      var end = start + 1;
      while (end < lines.length &&
          identical(lines[end].message, message) &&
          lines[end].index == lines[end - 1].index + 1) {
        end++;
      }
      final wraps = _rewrappedMessages[message] ??= {};
      final wrapped = wraps.putIfAbsent(
        settings.selected,
        () => _wrapMessage(
          settings.resolve(message),
          message,
          highlightNames: first.highlightNames,
        ),
      );
      final from = first.index * wrapped.length ~/ first.count;
      final to = ((lines[end - 1].index + 1) * wrapped.length / first.count)
          .ceil();
      result.addAll(wrapped.getRange(from, to.clamp(from, wrapped.length)));
      start = end;
    }
    return result;
  }

  @override
  Future<void> addLog(
    String message, {
    bool isDialogue = true,
    ConsoleLine kind = ConsoleLine.dialogue,
    bool paragraphBreakBefore = false,
    HDLocalizedMessage? localizedMessage,
  }) async {
    if (isDialogue && _logsPersistent) {
      consoleLog.clearEvents();
      _logsPersistent = false;
    }
    final lines = _wrapMessage(
      message,
      localizedMessage,
      highlightNames: isDialogue && kind != ConsoleLine.result,
    );

    // 획득·능력치 변화 같은 시스템 알림(`Notice`)은 대화창과 함께
    // 진행 기록에도 남겨 둔다.
    final mirrorToProgress = isDialogue && message.startsWith('@B[ ');
    var addSeparator = isDialogue &&
        !_recording &&
        paragraphBreakBefore &&
        linesPerPage > 1 &&
        consoleLog.eventLines.isNotEmpty &&
        consoleLog.eventLines.last.raw.trim().isNotEmpty;

    for (final line in lines) {
      if (isDialogue) {
        _logsPersistent = false;
        if (_recording) {
          _autoLines.add(line);
          _rememberResult(kind, line);
          continue;
        }
        // 문단 구분용 빈 줄은 대사의 첫 줄과 함께 표시한다.
        final needed = addSeparator ? 2 : 1;
        while (consoleLog.eventLines.length + needed > linesPerPage) {
          // 다음 내용이 실제로 도착한 경우에만 필요한 줄을 밀어 올린다.
          _hasNextLine = true;
          await waitForAnyKey();
          final overflow =
              (consoleLog.eventLines.length + needed - linesPerPage).clamp(
                0,
                consoleLog.eventLines.length,
              );
          consoleLog.eventLines.removeRange(0, overflow);
        }
        if (addSeparator) {
          consoleLog.appendEvent(const HDConsoleLine(''));
          addSeparator = false;
        }
        consoleLog.appendEvent(line);
        if (kind != ConsoleLine.result && line.raw.trim().isNotEmpty) {
          _needsRead = true;
        }
        _rememberResult(kind, line);
      }
      if (!isDialogue || mirrorToProgress) {
        consoleLog.appendProgress(line, maxLinesPerPage: _maxProgressLines);
        if (_infoPaneMode != HDInfoPaneMode.beholderEye) {
          _infoPaneMode = HDInfoPaneMode.eventLog;
          _infoPaneSeat = null;
        }
      }

      notifyListeners();
      // 결과는 한 번에 갱신해 다음 메뉴 입력과 이동을 지연시키지 않는다.
      if (kind != ConsoleLine.result) {
        await Future.delayed(const Duration(milliseconds: 10));
      }
    }
  }

  // 선택지는 본문과 달리 항목 하나가 화면에서 여러 줄로 접힐 수 있다.
  bool _menuFits(List<String> items) {
    var remaining = linesPerPage - consoleLog.eventLines.length;
    if (items.length > remaining) return false;
    final painter = TextPainter(textDirection: TextDirection.ltr);
    try {
      for (final item in items) {
        painter.text = HDTextUtils.parseRichText(item, baseStyle: _consoleStyle);
        // HDDialogPanel의 좌우 여백과 테두리를 제외한 실제 너비.
        painter.layout(maxWidth: HDConfig.consoleWidth - 2 * (16 + 1));
        remaining -= painter.computeLineMetrics().length;
        if (remaining < 0) return false;
      }
      return true;
    } finally {
      painter.dispose();
    }
  }

  @override
  Future<int> showMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    bool clearLogs = true,
    List<HDLocalizedMessage>? localizedItems,
  }) async {
    if (clearLogs) {
      this.clearLogs();
    } else if (_logsPersistent) {
      consoleLog.clearEvents();
      _logsPersistent = false;
    } else if (consoleLog.eventLines.isNotEmpty && !_menuFits(items)) {
      // 본문을 다 읽은 뒤 같은 머리글 아래 새 쪽에 선택지를 표시한다.
      if (_needsRead) await waitForAnyKey();
      consoleLog.clearEvents();
    }
    final menu = HDMenu(
      items,
      localizedItems: localizedItems ?? items.map(_captureStatic).toList(),
      initialChoice: initialChoice,
      enabledCount: enabledCount,
      clearLogs: clearLogs,
    );
    _activeMenu = menu;
    notifyListeners();
    return await menu._completer.future;
  }

  void chooseMenu(HDMenu menu, int choice) {
    if (!identical(menu, _activeMenu) || choice < 0 || choice > menu.enabledCount) {
      return;
    }
    _needsRead = false;
    _activeMenu = null;
    menu._completer.complete(choice);
    notifyListeners();
  }

  List<String> Function() _liveItems(
    List<String> items, {
    List<HDLocalizedMessage>? localized,
  }) {
    final settings = HDLanguageSettings();
    final originalLanguage = settings.selected.resourceLanguage;
    final originals = List<String>.of(items);
    if (items.firstOrNull == HDLanguageSettings.menuHeading) {
      return () => originals;
    }
    final messages = localized ?? originals.map(_captureStatic).toList();
    final cache = {originalLanguage: originals};
    final languageIndex = originals.indexWhere(
      (item) => item.startsWith('${HDLanguageSettings.menuHeading} '),
    );
    return () {
      final labels = cache.putIfAbsent(
        settings.selected.resourceLanguage,
        () => messages.map(settings.resolve).toList(),
      );
      if (languageIndex < 0) return labels;
      return List.of(labels)..[languageIndex] = settings.menuLabel;
    };
  }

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
    final window = HDSelectionWindow(
      choices: items,
      localizedChoices: _liveItems(items, localized: localizedItems),
      centered: centered,
      maxVisibleItems: maxVisibleItems,
      selectedIndex: initialChoice,
      enabledCount: enabledCount,
      disabledChoices: disabledChoices,
      x: x,
      y: y,
    );
    HDWindowManager().addWindow(window);
    try {
      final choice = await window.result;
      _needsRead = false;
      return choice;
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

  @override
  Future<void> showMessageWindow(String text, {int? x, int? y}) async {
    final live = _liveItems([text]);
    final window = HDMessageWindow(text, localizedText: () => live().single, x: x, y: y);
    HDWindowManager().addWindow(window);
    try {
      await window.waitForClose();
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

  @override
  Future<String?> askText(
    String prompt, {
    int maxLength = 8,
    String initial = '',
  }) async {
    final live = _liveItems([prompt]);
    final window = HDTextInputWindow(
      prompt: prompt,
      localizedPrompt: () => live().single,
      maxLength: maxLength,
      initial: initial,
    );
    HDWindowManager().addWindow(window);
    try {
      return await window.result;
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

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
    final liveTitle = _liveItems([title]);
    final window = HDPointAllocationWindow(
      title: title,
      labels: labels,
      localizedTitle: () => liveTitle().single,
      localizedLabels: _liveItems(labels),
      totalPoints: totalPoints,
      cap: cap,
      caps: caps,
      minValues: minValues,
      initialValues: initialValues,
      x: x,
      y: y,
    );
    HDWindowManager().addWindow(window);
    try {
      return await window.result;
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

  /// 0 = clear, 1 = fully covered. The shell paints [screenCoverColor]
  /// over everything at this opacity.
  final ValueNotifier<double> screenCover = ValueNotifier<double>(0);
  Color screenCoverColor = const Color(0xFF000000);

  Future<void> _animateCover(double from, double to, int milliseconds) async {
    const steps = 12;
    for (var i = 1; i <= steps; i++) {
      screenCover.value = from + (to - from) * i / steps;
      await Future.delayed(Duration(milliseconds: milliseconds ~/ steps));
    }
    screenCover.value = to;
  }

  @override
  Future<void> fade({required bool out, int milliseconds = 600}) async {
    final target = out ? 1.0 : 0.0;
    if (screenCover.value == target) return; // 이미 그 상태
    screenCoverColor = const Color(0xFF000000);
    await _animateCover(screenCover.value, target, milliseconds);
  }

  /// 지도 칸을 덮는 이름 목록 (`showNameList`). 비어 있으면 그리지 않는다.
  final ValueNotifier<List<({String text, int color})>> nameList =
      ValueNotifier(const []);

  @override
  void showNameList(List<({String text, int color})> lines) =>
      nameList.value = List.unmodifiable(lines);

  @override
  Future<bool> showEpisodeTitle(
    int episode,
    List<String> lines, {
    List<HDLocalizedMessage>? localizedLines,
  }) async {
    final window = HDEpisodeTitleWindow(
      episode,
      lines,
      localizedLines: _liveItems(lines, localized: localizedLines),
    );
    HDWindowManager().addWindow(window);
    try {
      return await window.finished;
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

  @override
  Future<void> showLetter(
    List<String> paragraphs, {
    List<HDLocalizedMessage>? localizedParagraphs,
    int color = 15,
    int mode = 0,
    List<List<List<int>>?>? pictures,
  }) async {
    final window = HDLetterWindow(
      paragraphs: paragraphs,
      localizedParagraphs: _liveItems(
        paragraphs,
        localized: localizedParagraphs,
      ),
      color: color.clamp(0, 15).toRadixString(16).toUpperCase(),
      mode: HDLetterMode.fromWire(mode),
      pictures: pictures,
    );
    HDWindowManager().addWindow(window);
    try {
      await window.waitForClose();
    } finally {
      HDWindowManager().removeWindow(window);
    }
  }

  @override
  Future<void> flash({int milliseconds = 120}) async {
    final before = screenCover.value;
    screenCoverColor = const Color(0xFFFFFFFF);
    screenCover.value = 0.85;
    await Future.delayed(Duration(milliseconds: milliseconds));
    screenCoverColor = const Color(0xFF000000);
    screenCover.value = before;
  }

  @override
  Future<void> waitForAnyKey() {
    if (_keyWaitCompleter != null) return _keyWaitCompleter!.future;
    _keyWaitCompleter = Completer<void>();
    notifyListeners();
    return _keyWaitCompleter!.future;
  }

  @override
  void clearLogs({bool keepResults = false}) {
    consoleLog.clearEvents();
    _needsRead = false;
    if (!keepResults) _results.clear();
    _logsPersistent = false;
    // Header lives with the body it titles — clearing the body clears
    // the header too (covers page-flush, narrative entry, and
    // endNarrative without each caller having to remember).
    _header = '';
    _localizedHeader = null;
    notifyListeners();
  }

  @override
  void setHeader(String text, {HDLocalizedMessage? localizedMessage}) {
    if (_logsPersistent && text.isNotEmpty) clearLogs();
    _header = text;
    _localizedHeader = localizedMessage ?? _captureStatic(text);
    notifyListeners();
  }

  @override
  void beginNarrative() {
    if (_narrativeActive) return;
    _narrativeActive = true;
    notifyListeners();
  }

  @override
  Future<void> endNarrative({
    String? summary,
    bool autoFlush = true,
    bool keepLogs = false,
  }) async {
    if (!keepLogs && !_logsPersistent) {
      if (autoFlush && _needsRead) await waitForAnyKey();
      consoleLog.clearEvents();
      _header = '';
      _localizedHeader = null;
      // 전환으로 중단된 사건의 결과를 새 화면에 가져가지 않는다.
      if (autoFlush) {
        consoleLog.eventLines.addAll(
          _results.skip(
            (_results.length - linesPerPage).clamp(0, _results.length),
          ),
        );
      }
    }
    _logsPersistent =
        consoleLog.eventLines.isNotEmpty || consoleLog.characterDetails != null;
    _results.clear();
    _needsRead = false;
    if (summary != null && summary.isNotEmpty) {
      // Wrap the summary the same way addLog() does, so it survives
      // word-wrap at the panel width and renders identically to other
      // progress lines.
      final lines = _wrapMessage(summary, null);
      for (final line in lines) {
        consoleLog.appendProgress(line, maxLinesPerPage: _maxProgressLines);
      }
    }
    _narrativeActive = false;
    notifyListeners();
  }

  /// Reset all observable state. Singleton means the fields persist
  /// across tests; this method gives a unit test a clean slate.
  @visibleForTesting
  void resetForTest() {
    consoleLog.clearEvents();
    consoleLog.clearProgress();
    _results.clear();
    _needsRead = false;
    _activeMenu = null;
    _header = '';
    _localizedHeader = null;
    _narrativeActive = false;
    _logsPersistent = false;
    _infoPaneMode = HDInfoPaneMode.partyStatus;
    _beholderEyeSteps = 0;
    _beholderEyeCaster = null;
    _infoPaneSeat = null;
    _inventoryTab = HDInventoryTab.items;
    _statusPaneMode = HDStatusPaneMode.overview;
    _keyWaitCompleter = null;
    _hasNextLine = false;
    _bonfireGame = null;
    screenCover.value = 0;
  }

  @override
  void refresh() => notifyListeners();

  @override
  Future<void> preloadAssets() async {
    try {
      await Flame.images.loadAll([
        HDConfig.mainSpriteSheet,
        HDConfig.playerClassSpriteSheet,
        HDConfig.mainTileSheet,
      ]);
    } catch (e) {
      debugPrint("Pre-cache error: $e");
    }
  }

  @override
  Future<void> animatePartyMove(int dx, int dy) async {
    final player = _bonfireGame?.player;
    if (player is HDPlayerSprite) {
      // forceMove drives the sprite tween and syncs domain coords on
      // each tile boundary.
      await player.forceMove(dx, dy);
      return;
    }
    // No viewport attached (headless / CLI / pre-onReady): bump domain
    // coordinates directly so script flow stays consistent.
    HDGameSession().party.move(dx, dy);
  }

  /// Called by the input dispatcher when a key arrives during dialogue.
  void dismissKeyWait() {
    if (_keyWaitCompleter != null && !_keyWaitCompleter!.isCompleted) {
      _hasNextLine = false;
      _needsRead = false;
      _keyWaitCompleter!.complete();
      _keyWaitCompleter = null;
      notifyListeners();
    }
  }
}
