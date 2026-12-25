import 'package:lore_world/lore_world.dart' show Member;
import '../../domain/console/localized_message.dart';

/// 대사는 확인 후 닫고, 결과는 바로 남기며, 단서는 확인 후에도 남긴다.
enum ConsoleLine { dialogue, result, clue }

/// Console rendering mode. The base layer is always [progress]; an
/// [overlay] sits on top during dialogue / menu / system-result cycles.
enum HDConsoleViewMode { progress, overlay }

/// Content shown in the tab-less bottom-left context pane (`288×160`).
///
/// Defaults to [partyStatus], shows an individual party member's compact sheet
/// in [characterStatus], party consumables/crystals in [inventory], and
/// switches automatically to [eventLog] when a field event or notice arrives.
enum HDInfoPaneMode {
  partyStatus,
  characterStatus,
  inventory,
  eventLog,
  beholderEye,
}

/// Active tab inside [HDInfoPaneMode.inventory].
enum HDInventoryTab { items, crystals }

/// Content shown in the bottom-right 6-member status table (`512×160`).
///
/// Defaults to [overview] (`이름 · 생명력 · 마력 · 방어 · 레벨 · 상태`) and
/// toggles to [health] (`이름 · 생명력 · 중독 · 기절 · 죽음 · 상태`) from the
/// main menu or by clicking the `상태` column header.
enum HDStatusPaneMode { overview, health }

/// Boundary between domain/application logic and the rendering surface.
///
/// Domain code that needs to print messages, wait for input, or pop a menu
/// should depend on this interface — never on a concrete UI class. A
/// headless test or an alternate frontend can supply its own implementation.
abstract class UiHost {
  /// Shows a menu and resolves to the selected 1-based index, or 0 for
  /// cancel. [items] index 0 is the title; remaining entries are choices.
  Future<int> showMenu(
    List<String> items, {
    int initialChoice = 1,
    int enabledCount = -1,
    bool clearLogs = true,
    List<HDLocalizedMessage>? localizedItems,
  });

  /// Shows a popup window menu and resolves to the selected 1-based index,
  /// or 0 for cancel. [items] index 0 is the title; remaining entries are choices.
  /// Separate cells with tabs (\t) to align columns across choices. Numeric cells align right.
  /// [disabledChoices] lists 1-based choices that stay visible but cannot be selected.
  /// [maxVisibleItems] controls how many rows are visible at once.
  /// [localizedItems] can provide translations of rows with dynamic values.
  ///
  /// [x] / [y] override the window's top-left position; null falls back
  /// to the host's default (console-aligned). The map-side main menu
  /// passes the legacy centred x to keep its current placement.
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
  });

  /// Shows a read-and-dismiss popup with [text] and resolves when the
  /// user closes it (Enter or Esc). Use this for signs and other
  /// one-shot messages — fixed size, no selection. For multi-page
  /// dialogue, use `addLog` + `waitForAnyKey` against the console.
  Future<void> showMessageWindow(String text, {int? x, int? y});

  /// Adds a line of text to the appropriate console pane.
  /// When [isDialogue] is true the text is treated as event/story output
  /// (auto-paginated, waits on overflow); otherwise it is a progress log
  /// (auto-scrolls).
  /// [paragraphBreakBefore] separates a new speech from existing dialogue.
  Future<void> addLog(
    String message, {
    bool isDialogue = true,
    ConsoleLine kind = ConsoleLine.dialogue,
    bool paragraphBreakBefore = false,
    HDLocalizedMessage? localizedMessage,
  });

  /// Blocks until the user presses any non-directional key (or its virtual
  /// equivalent).
  Future<void> waitForAnyKey();

  /// 본문과 머리글을 지운다. 쪽 넘김은 [keepResults]로 이번 사건의
  /// 결과를 보존한다. 명시적 초기화와 맵 전환은 결과까지 지운다.
  void clearLogs({bool keepResults = false});

  /// Sets the dialogue header line (top row of the dialogue panel).
  /// Pass an empty string to hide the header. Header text may include
  /// `@X..@@` color tags; conventionally `@B` (blue) is used.
  ///
  /// 자동 쪽 넘김은 머리글을 유지한다. [clearLogs]는 머리글도 지운다.
  void setHeader(String text, {HDLocalizedMessage? localizedMessage});

  /// Marks the start of a narrative cycle (dialogue, menu, system result).
  /// Keeps the overlay layer visible even when [events] briefly empties
  /// (e.g. between a page-flush PressAnyKey and the next dialogue line).
  ///
  /// Idempotent — re-entry within an active cycle is a no-op.
  void beginNarrative();

  /// 확인하지 않은 대사·단서만 기다리고 결과와 단서를 남긴다.
  /// [autoFlush]가 false이면 전환 중인 사건의 대기와 결과 복원을 생략한다.
  /// [keepLogs]는 도움말처럼 현재 본문 전체를 그대로 남길 때 쓴다.
  /// [summary]는 별도 진행 기록에 추가된다.
  Future<void> endNarrative({
    String? summary,
    bool autoFlush = true,
    bool keepLogs = false,
  });

  /// Active view in the bottom-left context pane (`288×160`).
  HDInfoPaneMode get infoPaneMode;

  /// Active tab inside [HDInfoPaneMode.inventory].
  HDInventoryTab get inventoryTab;

  /// Switches the bottom-left context pane to display [mode].
  ///
  /// When [mode] is [HDInfoPaneMode.characterStatus], [seat] selects the
  /// party slot (`0..5`) to display. When [mode] is [HDInfoPaneMode.inventory],
  /// [inventoryTab] selects the tab (`items` by default).
  void showInfoPane(
    HDInfoPaneMode mode, {
    int? seat,
    HDInventoryTab? inventoryTab,
  });

  /// Starts or replaces the live map in the bottom-left pane.
  void showBeholderEye(int steps, Member caster);

  /// The member sustaining the live map, independent of their party seat.
  Member? get beholderEyeCaster;

  /// Active mode of the bottom-right 6-member status table (`512×160`).
  HDStatusPaneMode get statusPaneMode;

  /// Switches the bottom-right 6-member status table to [mode].
  void showStatusPane(HDStatusPaneMode mode);

  /// Asks the rendering surface to redraw. Use after mutating session
  /// state in place (tile overrides, map-type swaps, a restored save)
  /// where no other notification would fire.
  ///
  /// Deliberately distinct from a *session-changed* notification: a map
  /// transition additionally resets the per-map progress scrollback,
  /// whereas [refresh] is a pure repaint request.
  void refresh();

  /// One-time preload of any assets the host needs to render the world
  /// (sprite sheets, tile sheets, fonts, …). Called once during boot
  /// before the gameplay session starts. Headless / CLI hosts may
  /// implement this as a no-op.
  Future<void> preloadAssets();

  /// Asks the player to type a short text (a character's name).
  ///
  /// The originals had the player assemble the name from an on-screen
  /// jamo table, which is what a 1995 DOS program without a Korean input
  /// method had to do. A text field does the same job; on a phone it
  /// raises the system keyboard. Returns null when cancelled.
  Future<String?> askText(
    String prompt, {
    int maxLength = 8,
    String initial = '',
  });

  /// Asks the player to distribute [totalPoints] across [labels] (each capped
  /// at [cap] or per-item [caps], with optional per-item [minValues]). Returns
  /// the chosen values summing to [totalPoints], or null when cancelled.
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
  });

  /// Dims the whole screen to black ([out]) or back ([out] false). The
  /// originals use a fade only in cutscenes (부록 D.5).
  Future<void> fade({required bool out, int milliseconds = 600});

  /// One white flash over the whole screen.
  Future<void> flash({int milliseconds = 120});

  /// 오프닝을 끝까지 보거나 건너뛰면 true, 외부에서 창을 닫으면 false.
  Future<bool> showEpisodeTitle(
    int episode,
    List<String> lines, {
    List<HDLocalizedMessage>? localizedLines,
  });

  /// 검은 화면 한 장에 글을 보이고 키를 기다린다 — 엔딩 글.
  /// [color] 는 원작 16색 번호(0~15), [mode] 는 `LETTER_*`(0 한 번에 ·
  /// 1 위로 흐름 · 2 번개). 게임 안의 대화 창과 달리 화면 전체를 쓴다.
  ///
  /// [pictures] 는 문단마다 왼쪽에 붙일 1부 인물 그림(`lore1_chara.png` 번호)이다.
  /// 줄마다 번호 목록, 없으면 null (1부 엔딩 「공헌한 인물」).
  Future<void> showLetter(
    List<String> paragraphs, {
    List<HDLocalizedMessage>? localizedParagraphs,
    int color = 15,
    int mode = 0,
    List<List<List<int>>?>? pictures,
  });

  /// 지도 칸을 검게 덮고 이름 목록을 쓴다 — 1부의 적 목록(이름만, 생명력에 따른 색).
  /// [lines] 가 비면 걷는다. 색은 원작 16색 번호다.
  void showNameList(List<({String text, int color})> lines);

  /// 전투 중 적 목록(`HDEnemyPane`)에서 직접 대상을 고를 수 있는지 여부.
  /// 헤드리스 시험 호스트는 false(기본)여서 기존처럼 `showWindowMenu` 를 쓴다.
  bool get supportsInlineEnemyPicker => false;
}

/// 자동 전투 기록을 페이지 대기 없이 쌓고 라운드 경계에서만 입력을 받는다.
abstract interface class AutoBattleConsole {
  void beginAutoLog();
  Future<bool> readAutoLog({required bool canContinue});
  void endAutoLog();
}
