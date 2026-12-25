import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lore_world/lore_world.dart' show Member;

import 'application/game_session.dart';
import 'application/language_settings.dart';
import 'application/ports/host_binding.dart';
import 'application/scripting/script_engine_adapter.dart';
import 'application/menu_flows.dart';
import 'application/tile_event_dispatcher.dart';
import 'domain/game_option.dart';
import 'domain/console/console_log.dart';
import 'domain/console/localized_message.dart';
import 'domain/map/map_model.dart';
import 'domain/party/party.dart';
import 'application/ports/movement_host.dart';
import 'application/ports/ui_host.dart';
import 'presentation/host/bundle_asset_source.dart';
import 'presentation/host/flutter_ui_host.dart';
import 'presentation/input/input_dispatcher.dart';
import 'presentation/input/input_mode.dart';
import 'presentation/input/virtual_input_state.dart';
import 'application/window_manager.dart';

export 'application/game_reload_exception.dart';
export 'application/game_session.dart' show HDScreenMode;
export 'application/ports/ui_host.dart';
export 'presentation/host/flutter_ui_host.dart' show HDMenu;
export 'presentation/input/input_mode.dart';

/// Thin facade over the layered subsystems:
/// - `HDGameSession`        session state (party, map, options, init flow)
/// - `HDFlutterUiHost`      console/menu/key-wait + `UiHost` impl
/// - `HDInputDispatcher`    keyboard routing
/// - `HDTileEventDispatcher`, `HDMenuFlows`  use-cases
///
/// Kept as a singleton so existing `HDGameMain()`/`ListenableBuilder` call
/// sites (and the original C++ port shape) keep working unchanged. Forwards
/// `notifyListeners()` from both the session and the host so a single
/// listenable still drives the whole UI.
class HDGameMain with ChangeNotifier implements UiHost, PartyMovementHost {
  static final HDGameMain _instance = HDGameMain._internal();
  factory HDGameMain() => _instance;

  final HDFlutterUiHost _host = HDFlutterUiHost();
  final HDGameSession _session = HDGameSession();

  // --- session facade ---
  int get sessionId => _session.sessionId;
  set sessionId(int v) => _session.sessionId = v;
  MapModel? get map => _session.map;
  HDScreenMode get screenMode => _session.screenMode;
  String? get errorMessage => _session.errorMessage;
  int get mapVersion => _session.mapVersion;
  set mapVersion(int v) => _session.mapVersion = v;
  HDParty get party => _session.party;
  HDGameOption get gameOption => _session.gameOption;

  /// Whether (x, y) is inside the area the party may walk — the originals
  /// keep a margin at the map edge so the view never shows beyond it.
  bool isInsideWalkRange(int x, int y) => _session.isInsideWalkRange(x, y);
  void setNewMap(MapModel newMap) => _session.setNewMap(newMap);

  /// Map transition entry from any path (cm2 `LoadScript`, native
  /// `loadMapScript`, save/load). Tears down the presentation-side
  /// overlay window stack before delegating; battle state and the
  /// native script swap are handled inside `HDGameSession`.
  Future<bool> loadMapFromFile(String fileName) {
    HDWindowManager().clear();
    return _session.loadMapFromFile(fileName);
  }

  /// Releases all current map resources; sets map to null so the widget
  /// layer can detect the pending transition and show a loading state.
  void clearCurrentMap() {
    HDWindowManager().clear();
    _session.clearCurrentMap();
  }

  bool get hasPendingNavigation =>
      HDScriptEngine().pendingNavigation != null;

  /// Loads the map stored by the most recent `LoadScript` call, following
  /// exactly the same path as the startup `LoadScript` (load and place the
  /// party → publish the map → FLAG_MAP run).
  Future<void> navigateToPending() =>
      HDScriptEngine().executePendingNavigation();

  MapModel? _lastObservedMap;

  bool get isScriptRunning => HDTileEventDispatcher().isScriptRunning;

  // --- UI host facade ---
  HDMenu? get activeMenu => _host.activeMenu;
  void chooseMenu(HDMenu menu, int choice) => _host.chooseMenu(menu, choice);

  List<String> get progressLogs => _host.displayProgress;
  List<String> get eventLogs => _host.displayEvents;
  List<HDConsoleLine> get dialogueLines => _host.displayDialogue;
  bool get hasRelocalizedEvents => _host.hasRelocalizedEvents;
  HDCharacterDetails? get characterDetails => _host.consoleLog.characterDetails;
  String get dialogHeader => _host.header;
  HDConsoleViewMode get viewMode => _host.viewMode;
  @override
  HDInfoPaneMode get infoPaneMode => _host.infoPaneMode;
  int get beholderEyeSteps => _host.beholderEyeSteps;

  @override
  Member? get beholderEyeCaster => _host.beholderEyeCaster;

  @override
  void showBeholderEye(int steps, Member caster) =>
      _host.showBeholderEye(steps, caster);

  int? get infoPaneSeat => _host.infoPaneSeat;
  @override
  HDInventoryTab get inventoryTab => _host.inventoryTab;
  @override
  HDStatusPaneMode get statusPaneMode => _host.statusPaneMode;
  bool get isWaitingForKey => _host.isWaitingForKey;
  bool get hasNextLine => _host.hasNextLine;

  @override
  Future<void> addLog(
    String message, {
    bool isDialogue = true,
    ConsoleLine kind = ConsoleLine.dialogue,
    bool paragraphBreakBefore = false,
    HDLocalizedMessage? localizedMessage,
  }) => _host.addLog(
    message,
    isDialogue: isDialogue,
    kind: kind,
    paragraphBreakBefore: paragraphBreakBefore,
    localizedMessage: localizedMessage,
  );

  @override
  bool get supportsInlineEnemyPicker => _host.supportsInlineEnemyPicker;

  @override
  Future<int> showMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    bool clearLogs = true,
    List<HDLocalizedMessage>? localizedItems,
  }) => _host.showMenu(
    items,
    initialChoice: initialChoice,
    enabledCount: enabledCount,
    clearLogs: clearLogs,
    localizedItems: localizedItems,
  );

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
  }) => _host.showWindowMenu(
    items,
    centered: centered,
    maxVisibleItems: maxVisibleItems,
    localizedItems: localizedItems,
    initialChoice: initialChoice,
    enabledCount: enabledCount,
    disabledChoices: disabledChoices,
    x: x,
    y: y,
  );

  @override
  Future<void> showMessageWindow(String text, {int? x, int? y}) =>
      _host.showMessageWindow(text, x: x, y: y);

  @override
  Future<void> waitForAnyKey() => _host.waitForAnyKey();

  @override
  Future<String?> askText(
    String prompt, {
    int maxLength = 8,
    String initial = '',
  }) => _host.askText(prompt, maxLength: maxLength, initial: initial);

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
  }) => _host.allocatePoints(
    title: title,
    labels: labels,
    totalPoints: totalPoints,
    cap: cap,
    caps: caps,
    minValues: minValues,
    initialValues: initialValues,
    x: x,
    y: y,
  );

  @override
  Future<void> fade({required bool out, int milliseconds = 600}) =>
      _host.fade(out: out, milliseconds: milliseconds);

  @override
  Future<void> flash({int milliseconds = 120}) =>
      _host.flash(milliseconds: milliseconds);

  @override
  Future<bool> showEpisodeTitle(
    int episode,
    List<String> lines, {
    List<HDLocalizedMessage>? localizedLines,
  }) => _host.showEpisodeTitle(episode, lines, localizedLines: localizedLines);

  @override
  Future<void> showLetter(
    List<String> paragraphs, {
    List<HDLocalizedMessage>? localizedParagraphs,
    int color = 15,
    int mode = 0,
    List<List<List<int>>?>? pictures,
  }) => _host.showLetter(
    paragraphs,
    localizedParagraphs: localizedParagraphs,
    color: color,
    mode: mode,
    pictures: pictures,
  );

  @override
  void showNameList(List<({String text, int color})> lines) =>
      _host.showNameList(lines);

  @override
  void clearLogs({bool keepResults = false}) => _host.clearLogs(keepResults: keepResults);

  @override
  void setHeader(String text, {HDLocalizedMessage? localizedMessage}) =>
      _host.setHeader(text, localizedMessage: localizedMessage);

  @override
  void beginNarrative() => _host.beginNarrative();

  @override
  Future<void> endNarrative({
    String? summary,
    bool autoFlush = true,
    bool keepLogs = false,
  }) => _host.endNarrative(
    summary: summary,
    autoFlush: autoFlush,
    keepLogs: keepLogs,
  );

  @override
  void showInfoPane(
    HDInfoPaneMode mode, {
    int? seat,
    HDInventoryTab? inventoryTab,
  }) => _host.showInfoPane(mode, seat: seat, inventoryTab: inventoryTab);

  @override
  void showStatusPane(HDStatusPaneMode mode) => _host.showStatusPane(mode);

  /// 좌·우하단을 기본 일행 상황 화면으로 복귀한다 (`P` / `F1`).
  void showPartyOverview() {
    showInfoPane(HDInfoPaneMode.partyStatus);
    showStatusPane(HDStatusPaneMode.overview);
  }

  /// 좌하단에 가진 물품 화면을 연다. 이미 물품 화면이면 물품 ↔ 크리스탈 탭을 전환한다 (`I` / `F2`).
  void openOrToggleInventory() {
    if (infoPaneMode == HDInfoPaneMode.inventory) {
      final next = inventoryTab == HDInventoryTab.items
          ? HDInventoryTab.crystals
          : HDInventoryTab.items;
      showInfoPane(HDInfoPaneMode.inventory, inventoryTab: next);
    } else {
      showInfoPane(
        HDInfoPaneMode.inventory,
        inventoryTab: HDInventoryTab.items,
      );
    }
  }

  /// 좌하단 개인 상황을 열거나, 이미 보고 있으면 다음 동료로 순환한다 (`V` / `F3`).
  void cycleCharacterStatus() {
    final seats = party.world.presentSeats;
    if (seats.isEmpty) return;
    if (infoPaneMode == HDInfoPaneMode.characterStatus &&
        infoPaneSeat != null) {
      final idx = seats.indexOf(infoPaneSeat!);
      final nextSeat = idx >= 0 ? seats[(idx + 1) % seats.length] : seats.first;
      showInfoPane(HDInfoPaneMode.characterStatus, seat: nextSeat);
    } else {
      showInfoPane(HDInfoPaneMode.characterStatus, seat: seats.first);
    }
  }

  /// 우하단 상태표를 기본 상태표 ↔ 건강 상태표로 전환한다 (`Q` / `F4`).
  void toggleHealthStatus() {
    showStatusPane(
      statusPaneMode == HDStatusPaneMode.health
          ? HDStatusPaneMode.overview
          : HDStatusPaneMode.health,
    );
  }

  /// 우하단 상태표 행 클릭 시 좌하단에서 해당 인물의 개인 상황을 열거나,
  /// 이미 보고 있는 인물을 다시 클릭하면 일행의 상황으로 되돌린다.
  void inspectCharacter(int seat) {
    if (party.world.member(seat) == null) return;
    if (infoPaneMode == HDInfoPaneMode.characterStatus &&
        infoPaneSeat == seat) {
      showInfoPane(HDInfoPaneMode.partyStatus);
    } else {
      showInfoPane(HDInfoPaneMode.characterStatus, seat: seat);
    }
  }

  @override
  Future<void> preloadAssets() => _host.preloadAssets();

  @override
  Future<void> animatePartyMove(int dx, int dy) =>
      _host.animatePartyMove(dx, dy);

  void dismissKeyWait() => _host.dismissKeyWait();

  HDInputMode get currentInputMode {
    if (_session.farSight != null) return HDInputMode.farSight;
    if (HDWindowManager().windows.isNotEmpty) return HDInputMode.window;
    if (activeMenu != null) return HDInputMode.menu;
    if (isWaitingForKey) return HDInputMode.dialogue;
    return HDInputMode.map;
  }

  @override
  void refresh() => notifyListeners();

  HDGameMain._internal() {
    // Composition root: hand the application layer its ports so nothing
    // under `application/` has to name a presentation class.
    HDHosts().bind(
      ui: _host,
      movement: _host,
      assets: HDBundleAssetSource(),
    );
    HDInputDispatcher().registerGlobalHandler();
    _lastObservedMap = _session.map;
    // Forward host + session changes so a single ListenableBuilder on
    // HDGameMain catches both.
    _host.addListener(notifyListeners);
    HDLanguageSettings().addListener(notifyListeners);
    _session.addListener(_onSessionChanged);
  }

  /// Bridges session-level state changes into facade listeners *and*
  /// performs a side-effect that crosses the application/presentation
  /// boundary: on map transitions, the per-map progress scrollback is
  /// cleared (map = natural context boundary).
  void _onSessionChanged() {
    if (!identical(_session.map, _lastObservedMap)) {
      HDVirtualInputState().resetMapInput();
      _lastObservedMap = _session.map;
      if (_session.map != null) {
        _host.clearLogs();
        _host.consoleLog.clearProgress();
        _host.showInfoPane(HDInfoPaneMode.partyStatus);
        _host.showStatusPane(HDStatusPaneMode.overview);
      } else if (infoPaneMode == HDInfoPaneMode.beholderEye) {
        _host.showInfoPane(HDInfoPaneMode.partyStatus);
      }
    }
    notifyListeners();
  }

  bool processKey(LogicalKeyboardKey key) =>
      HDInputDispatcher().process(key);

  @override
  void notifyListeners() {
    Future.microtask(() {
      if (hasListeners) super.notifyListeners();
    });
  }

  /// Boot sequence: ask the host to preload its rendering assets, then
  /// hand off to `HDGameSession.init()` for the gameplay boot. The
  /// facade no longer names Flame/Bonfire — the host owns its surfaces.
  Future<void> init() async {
    await _host.preloadAssets();
    await _session.init();
  }

  void update(double dt) {
    // Main loop update
  }

  void render() {
    // Main loop render (Bonfire handles most)
  }

  // --- menu flow facade (delegates to HDMenuFlows) ---
  Future<void> showMainMenu() => HDMenuFlows().showMainMenu();
  Future<void> openAbilityMenu() => HDMenuFlows().openAbilityMenu();
  Future<void> openEspMenu() => HDMenuFlows().openEspMenu();
  Future<void> openEquipmentMenu() => HDMenuFlows().openEquipmentMenu();
  Future<void> openDiscardBackpackMenu() => HDMenuFlows().openDiscardBackpackMenu();
  Future<void> openRestMenu() => HDMenuFlows().openRestMenu();
  Future<void> openGameOptionMenu() => HDMenuFlows().openGameOptionMenu();
  Future<void> showPartyStatus() => HDMenuFlows().showPartyStatus();
  Future<void> showHealthStatus() => HDMenuFlows().showHealthStatus();
  Future<void> showCharacterStatus() => HDMenuFlows().showCharacterStatus();
  Future<void> restHere() => HDMenuFlows().restHere();
  Future<void> selectGameOption() => HDMenuFlows().selectGameOption();
  Future<void> selectDifficulty() => HDMenuFlows().selectDifficulty();
  Future<bool> selectLoadMenu() => HDMenuFlows().selectLoadMenu();
  Future<bool> selectSaveMenu() => HDMenuFlows().selectSaveMenu();
  Future<void> processGameOver(int exitCode) =>
      HDMenuFlows().processGameOver(exitCode);

  Future<void> completeWalkingStep() async {
    final walkingMap = map;
    final eyeWasActive = beholderEyeSteps > 0;
    final buffs = party.world.buffs;
    await checkTileEvent(party.x, party.y);
    if (identical(walkingMap, map) &&
        identical(buffs, party.world.buffs) &&
        buffs.hasSightPower) {
      buffs.finishWalkingStep();
      party.notifyListeners();
    }
    // Let the last step's logs reach the record before restoring party info.
    if (eyeWasActive && identical(walkingMap, map)) {
      _host.advanceBeholderEye();
    }
  }

  Future<void> checkTileEvent(
    int x,
    int y, {
    bool isInteraction = false,
  }) => HDTileEventDispatcher().check(
    map: map,
    party: party,
    host: this,
    x: x,
    y: y,
    isInteraction: isInteraction,
  );
}
