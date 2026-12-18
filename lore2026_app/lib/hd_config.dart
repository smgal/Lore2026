class HDConfig {
  // --- Player Settings ---
  /// 한 타일(32px) 이동에 걸리는 시간 스펙.
  /// 기존 속도(200px/s → 32px / 200 = 160ms)를 기준으로 120ms ~ 200ms 범위를
  /// 정의하고, 타일 크기(32px)의 정수 약수 프레임 수 중 가장 가까운 값을 쓴다.
  /// (60Hz: 8프레임 × 4px = 133.3ms, 120Hz: 16프레임 × 2px = 133.3ms)
  static const int tileMoveMinMs = 120;
  static const int tileMoveMaxMs = 200;
  static const int tileMoveTargetMs = 160;
  static const double defaultRefreshRateHz = 60.0;
  static const double playerMoveSpeed = 200.0; // Legacy reference (32px / 160ms)

  // --- Map Settings ---
  static const int tileSizePx = 32;
  static const double tileSize = 32.0;
  static const int mapHandicapMax = 4;

  /// 실행 중 변경 가능. 픽셀 시야가 우선이며 끄면 기존 타일 시야를 쓴다.
  static bool pixelLoSEnabled = true;

  /// 두 시야를 모두 끄면 벽 가림만 해제한다. 초감각의 사건 표시는 별개다.
  static bool gridLoSEnabled = true;

  // --- Display Settings ---
  static const double gameScreenWidth = 800.0;
  static const double gameScreenHeight = 480.0;
  static const double mapViewportWidth = 288.0;
  // Total top-left height (320px) stays aligned with consoleHeight and title art.
  // In-game splits this into a 32px info bar + 288×288 (9×9 tile) square map.
  static const double mapViewportHeight = 320.0;
  static const double mapHeaderHeight = 32.0;
  static const double mapAreaHeight = mapViewportHeight - mapHeaderHeight;
  static const bool showTitleReplayLocations = true;
  static const double consoleWidth = 512.0;
  static const double consoleHeight = 320.0;
  static const double consoleFontSize = 16.0;
  static const scriptFonts = [
    'LoreOrc',
    'LoreKobold',
    'LoreTroll',
    'LoreDraconian',
  ];
  static const double consoleLineHeight = 1.2;

  /// Vertical gap between header/body/footer sections inside the dialog
  /// panel. 150% of one body line — distinguishes section boundaries
  /// without drawing visible separators.
  static const double dialogSectionGap =
      consoleFontSize * consoleLineHeight * 1.5;

  // Bottom-left: party resource/buff HUD + adventure log (under map column).
  static const double inputPanelWidth = 288.0;
  static const double inputPanelHeight = 160.0;

  // Bottom-right: expanded 6-member character status table (under dialog column).
  static const double statusPanelWidth = 512.0;
  static const double statusPanelHeight = 160.0;
  static const double statusFontSize = 16.0;
  static const double statusLineHeight = 1.2;

  // Popup message window (e.g. signs). Width is fixed regardless of text;
  // height has a hard cap — overlong messages clip rather than grow the box.
  // Sign popups always render at exactly these dimensions.
  static const int messageWindowX = 288; // console-aligned, matches selection
  static const int messageWindowY = 100;
  static const int messageWindowWidth = 400;
  static const int messageWindowHeight = 200;

  // --- Scripting Settings ---

  /// Events page size for the narrative overlay. Sized to fit inside
  /// the 320×512 console panel given the current font: a 16pt line at
  /// height multiplier 1.2 occupies 19.2px, leaving ~256px of usable
  /// vertical space (320 minus 16 padding minus 48 prompt area).
  static const int maxLinesPerPage = 13;

  /// Rolling buffer for the always-visible progress base layer. Bigger
  /// than [maxLinesPerPage] so the player can scroll back through
  /// movement / ambient messages within the current map (the buffer is
  /// cleared on map transitions).
  static const int maxProgressLines = 200;

  // --- Asset Paths ---
  static const String mainSpriteSheet = 'lore_sprite_transparent.png';
  static const String playerClassSpriteSheet = 'lore_player_classes.png';
  static const String mainTileSheet = 'Lore_A5.png';
  static const String objectSheet = 'Lore_B.png';
}
