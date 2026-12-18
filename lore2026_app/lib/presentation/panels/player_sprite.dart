import 'dart:async';
import 'dart:ui' as ui;
import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lore_world/lore_world.dart';
import '../../application/field_rules.dart';
import '../../application/game_session.dart';
import '../../domain/map/tile_move_plan.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../domain/map/tile_properties.dart';
import '../input/virtual_input_state.dart';

/// 주인공(일행 1번) 맵 스프라이트 외형 세트 (`lore_player_classes.png` 기준).
///
/// 각 줄([sheetRow])은 `[열 0: 아래, 1: 위, 2: 오른쪽, 3: 왼쪽]` 4칸(24×24px)이다.
enum HDPlayerAppearance {
  /// 투사 — 비무장(원작 0~3) / 무장(원작 4~7).
  fighterUnarmed(0),
  fighterArmed(1),

  /// 기사 — 비무장 / 무장.
  knightUnarmed(2),
  knightArmed(3),

  /// 검사 — 비무장 / 무장.
  swordsmanUnarmed(4),
  swordsmanArmed(5),

  /// 사냥꾼 — 비무장 / 무장.
  hunterUnarmed(6),
  hunterArmed(7),

  /// 전투승 — 비무장 / 전투 태세.
  monkUnarmed(8),
  monkArmed(9),

  /// 암살자 — 비무장 / 무장.
  assassinUnarmed(10),
  assassinArmed(11),

  /// 전사(성기사) — 비무장 / 무장.
  paladinUnarmed(12),
  paladinArmed(13),

  /// 제1부 에스퍼 — 마법사가 아닌 인간 주인공 모습(비무장 / 무장).
  esperUnarmed(14),
  esperArmed(15),

  /// 제1부 반신반인(전투사 계열) — 비무장 / 무장.
  demigodFighterUnarmed(16),
  demigodFighterArmed(17),

  /// 마법사 계열 (장소와 무관하게 항상 마법사 모습).
  mage(18),
  conjurer(19),
  sorcerer(20),
  wizard(21),
  necromancer(22),
  archmage(23),
  timewalker(24),

  /// 제1부 반신반인(마법사 계열).
  demigodMage(25);

  const HDPlayerAppearance(this.sheetRow);

  final int sheetRow;

  /// [faced] (0: 아래, 1: 위, 2: 오른쪽, 3: 왼쪽)에 해당하는 시트 열 번호.
  int columnFor(int faced) => faced >= 0 && faced <= 3 ? faced : 0;
}

/// 일행 순서상 1번에 해당하는 인물(숨김 제외 가장 앞 자리).
Member? partySpriteLeader(LoreWorld world) {
  final present = world.presentMembers;
  return present.isEmpty ? null : present.first;
}

/// 일행 1번 인물의 직업과 맵 조우 상태에 맞는 스프라이트 외형을 고른다.
///
/// - 마법사 계열(`Family.mage`)은 장소와 무관하게 해당 직업의 마법사 모습 —
///   단, 제1부 전용 에스퍼(`ClassId.esper`)는 마법사가 아닌 인간 모습으로
///   조우 여부에 따라 비무장/무장을 전환한다.
/// - 전투사 계열(및 기본값)은 현재 맵에 무작위 조우가 켜져 있으면 무장,
///   아니면 비무장 모습을 쓴다.
HDPlayerAppearance resolvePlayerAppearance({
  required Member? leader,
  required bool hasEncounters,
}) {
  if (leader == null) {
    return hasEncounters
        ? HDPlayerAppearance.fighterArmed
        : HDPlayerAppearance.fighterUnarmed;
  }
  return _classAppearance(leader.family, leader.classId, hasEncounters);
}

HDPlayerAppearance _classAppearance(
  Family family,
  int classId,
  bool hasEncounters,
) {
  if (family == Family.mage) {
    return switch (classId) {
      ClassId.esper =>
        hasEncounters
            ? HDPlayerAppearance.esperArmed
            : HDPlayerAppearance.esperUnarmed,
      ClassId.conjurer => HDPlayerAppearance.conjurer,
      ClassId.sorcerer => HDPlayerAppearance.sorcerer,
      ClassId.wizard => HDPlayerAppearance.wizard,
      ClassId.necromancer => HDPlayerAppearance.necromancer,
      ClassId.archmage => HDPlayerAppearance.archmage,
      ClassId.timewalker => HDPlayerAppearance.timewalker,
      ClassId.demigod => HDPlayerAppearance.demigodMage,
      _ => HDPlayerAppearance.mage,
    };
  }
  return switch (classId) {
    ClassId.knight =>
      hasEncounters
          ? HDPlayerAppearance.knightArmed
          : HDPlayerAppearance.knightUnarmed,
    ClassId.swordsman =>
      hasEncounters
          ? HDPlayerAppearance.swordsmanArmed
          : HDPlayerAppearance.swordsmanUnarmed,
    ClassId.hunter =>
      hasEncounters
          ? HDPlayerAppearance.hunterArmed
          : HDPlayerAppearance.hunterUnarmed,
    ClassId.monk =>
      hasEncounters
          ? HDPlayerAppearance.monkArmed
          : HDPlayerAppearance.monkUnarmed,
    ClassId.assassin =>
      hasEncounters
          ? HDPlayerAppearance.assassinArmed
          : HDPlayerAppearance.assassinUnarmed,
    ClassId.paladin =>
      hasEncounters
          ? HDPlayerAppearance.paladinArmed
          : HDPlayerAppearance.paladinUnarmed,
    ClassId.demigod =>
      hasEncounters
          ? HDPlayerAppearance.demigodFighterArmed
          : HDPlayerAppearance.demigodFighterUnarmed,
    _ =>
      hasEncounters
          ? HDPlayerAppearance.fighterArmed
          : HDPlayerAppearance.fighterUnarmed,
  };
}

class HDPlayerSprite extends SimplePlayer with BlockMovementCollision {
  static const int tileSizePx = HDConfig.tileSizePx;
  static const double tileSize = HDConfig.tileSize;
  static final _previewClasses = classTable
      .where((c) => c.selectable)
      .toList(growable: false);
  final HDParty party;
  final TileMovePlan? _fixedMovePlan;

  JoystickDirectionalEvent? _currentInput;
  bool _isMoving = false;
  int _moveDx = 0;
  int _moveDy = 0;
  int _startTileX = 0;
  int _startTileY = 0;
  int _targetTileX = 0;
  int _targetTileY = 0;
  int _stepFrame = 0;
  late TileMovePlan _activeMovePlan;
  int? _lastInteractedX;
  int? _lastInteractedY;

  // For script engine to await movement completion
  Completer<void>? _scriptMoveCompleter;
  int _scriptDx = 0;
  int _scriptDy = 0;
  String? _lastMoveLog;

  int? _previewClassIndex;
  late HDPlayerAppearance _currentAppearance = appearance;
  final Map<HDPlayerAppearance, SimpleDirectionAnimation> _animations = {};

  HDPlayerSprite(this.party, {TileMovePlan? movePlan})
    : _fixedMovePlan = movePlan,
      super(
        position: Vector2(party.x * tileSize, party.y * tileSize),
        size: Vector2(tileSize, tileSize),
        speed: HDConfig.playerMoveSpeed,
      ) {
    _activeMovePlan = _resolveMovePlan();
  }

  /// The appearance selected for the current map frame, including a preview.
  HDPlayerAppearance get appearance {
    final hasEncounters = HDGameSession().mapRuntime.hasEncounters;
    final index = _previewClassIndex;
    if (index != null) {
      final preview = _previewClasses[index];
      return _classAppearance(preview.family, preview.id, hasEncounters);
    }
    return resolvePlayerAppearance(
      leader: partySpriteLeader(party.world),
      hasEncounters: hasEncounters,
    );
  }

  /// Preview the common classes in order without changing the party.
  void cycleAppearancePreview({bool reset = false}) {
    _previewClassIndex = reset
        ? null
        : ((_previewClassIndex ?? -1) + 1) % _previewClasses.length;
    _syncAppearance();
  }

  static SpriteAnimation _spriteAnimFromSheet(
    ui.Image image,
    int row,
    int col,
  ) {
    final sprite = Sprite(
      image,
      srcPosition: Vector2(col * 24.0, row * 24.0),
      srcSize: Vector2(24, 24),
    );
    sprite.paint.filterQuality = FilterQuality.none;
    return SpriteAnimation.spriteList([sprite], stepTime: 1);
  }

  static SimpleDirectionAnimation _buildSyncAnimation(
    ui.Image image,
    HDPlayerAppearance appearance,
  ) {
    final row = appearance.sheetRow;
    final down = _spriteAnimFromSheet(image, row, 0);
    final up = _spriteAnimFromSheet(image, row, 1);
    final right = _spriteAnimFromSheet(image, row, 2);
    final left = _spriteAnimFromSheet(image, row, 3);
    return SimpleDirectionAnimation(
      idleRight: right,
      runRight: right,
      idleLeft: left,
      runLeft: left,
      idleUp: up,
      runUp: up,
      idleDown: down,
      runDown: down,
      enabledFlipX: false,
    );
  }

  TileMovePlan _resolveMovePlan() {
    final fixed = _fixedMovePlan;
    if (fixed != null) return fixed;
    double hz = HDConfig.defaultRefreshRateHz;
    final displays = WidgetsBinding.instance.platformDispatcher.displays;
    if (displays.isNotEmpty && displays.first.refreshRate > 0) {
      hz = displays.first.refreshRate;
    }
    return TileMovePlan.resolve(
      tileSizePx: tileSizePx,
      refreshRateHz: hz,
      minMs: HDConfig.tileMoveMinMs,
      maxMs: HDConfig.tileMoveMaxMs,
      targetMs: HDConfig.tileMoveTargetMs,
    );
  }

  Future<void> _preloadAppearanceAnimations() async {
    try {
      final image = await Flame.images.load(HDConfig.playerClassSpriteSheet);
      for (final appearance in HDPlayerAppearance.values) {
        final anim = _buildSyncAnimation(image, appearance);
        await anim.onLoad(gameRef);
        _animations[appearance] = anim;
      }
      _currentAppearance = appearance;
      final current = _animations[_currentAppearance];
      if (current != null) {
        animation = current;
      }
    } catch (e) {
      debugPrint("Error preloading player sprite appearances: $e");
    }
  }

  void _syncAppearance() {
    final next = appearance;
    if (next == _currentAppearance) return;
    _currentAppearance = next;
    final nextAnim = _animations[next];
    if (nextAnim != null) {
      animation = nextAnim;
      _playDirectionAnimation(running: _isMoving);
    }
  }

  void _playDirectionAnimation({required bool running}) {
    switch (lastDirection) {
      case Direction.left:
        animation?.play(
          running ? SimpleAnimationEnum.runLeft : SimpleAnimationEnum.idleLeft,
        );
        break;
      case Direction.right:
        animation?.play(
          running
              ? SimpleAnimationEnum.runRight
              : SimpleAnimationEnum.idleRight,
        );
        break;
      case Direction.up:
        animation?.play(
          running ? SimpleAnimationEnum.runUp : SimpleAnimationEnum.idleUp,
        );
        break;
      case Direction.down:
        animation?.play(
          running ? SimpleAnimationEnum.runDown : SimpleAnimationEnum.idleDown,
        );
        break;
      default:
        if (!running) idle();
        break;
    }
  }

  @override
  void onJoystickChangeDirectional(JoystickDirectionalEvent event) {
    _currentInput = event;
  }

  @override
  Future<void> onLoad() async {
    // Force initial position to match party model (safety for save/load)
    position.setValues(
      (party.x * tileSizePx).toDouble(),
      (party.y * tileSizePx).toDouble(),
    );

    // Sync initial direction
    // 0: Down, 1: Up, 2: Right, 3: Left
    switch (party.faced) {
      case 0:
        lastDirection = Direction.down;
        break;
      case 1:
        lastDirection = Direction.up;
        break;
      case 2:
        lastDirection = Direction.right;
        break;
      case 3:
        lastDirection = Direction.left;
        break;
    }
    await _preloadAppearanceAnimations();
    await super.onLoad();
    idle();
    _syncCameraToPlayer();
  }

  bool _actionPressed = false;

  /// Last frame's input mode. Used to detect non-map → map transitions:
  /// the keystroke that just closed an overlay (Enter dismissing a sign,
  /// menu confirm, etc.) must not double as the start of a new interact.
  HDInputMode? _lastInputMode;

  void _syncCameraToPlayer() {
    if (!hasGameRef) return;
    gameRef.camera.stop();
    gameRef.camera.position = Vector2(
      position.x.roundToDouble() + tileSizePx / 2,
      position.y.roundToDouble() + tileSizePx / 2,
    );
  }

  @override
  void render(Canvas canvas) {
    // `Party::Hide` — 그림만 감춘다. 카메라는 [update] 가 계속 따라간다.
    if (party.hidden) return;
    super.render(canvas);
  }

  @override
  void update(double dt) {
    _syncAppearance();
    super.update(dt);

    // Synchronize visual position if the script engine
    // (e.g. WarpPrevPos, LoadScript) teleported the player externally.
    if (!_isMoving) {
      final trueX = (party.x * tileSizePx).toDouble();
      final trueY = (party.y * tileSizePx).toDouble();
      if (position.x != trueX || position.y != trueY) {
        position.setValues(trueX, trueY);
      }
    }

    // Check for interaction keys (Enter)
    final mode = HDGameMain().currentInputMode;
    // 짧게 누르고 뗀 Enter 도 한 번은 말 걸기다 (`HDVirtualInputState.tapAction`).
    final actionTapped = HDVirtualInputState().takeActionTap();
    bool isActionKeyPressed =
        HardwareKeyboard.instance.isLogicalKeyPressed(
          LogicalKeyboardKey.enter,
        ) ||
        HardwareKeyboard.instance.isLogicalKeyPressed(
          LogicalKeyboardKey.numpadEnter,
        ) ||
        HDVirtualInputState().actionPressed ||
        actionTapped;

    final justEnteredMapMode =
        _lastInputMode != null &&
        _lastInputMode != HDInputMode.map &&
        mode == HDInputMode.map;
    _lastInputMode = mode;

    // The keystroke that just transitioned us back to map mode is most
    // likely the same key that closed the overlay (Enter dismissing a
    // sign, menu confirm, etc.). Force-latch so it doesn't immediately
    // re-trigger interact on the same frame — the user has to release
    // the key first.
    if (justEnteredMapMode && isActionKeyPressed) {
      _actionPressed = true;
    }

    if (mode == HDInputMode.map && isActionKeyPressed) {
      if (!_actionPressed) {
        _actionPressed = true;
        _interactWithFacingTile();
      }
    } else if (!isActionKeyPressed) {
      // Key released — re-arm.
      _actionPressed = false;
    }

    if (_isMoving) {
      _advanceTileStep();
    } else {
      _checkInput();
    }

    // Force camera to follow player AFTER position updates so player and
    // camera stay locked to the exact same integer pixel on every frame.
    _syncCameraToPlayer();
  }

  void _advanceTileStep() {
    _stepFrame++;
    final movedPx = _stepFrame * _activeMovePlan.pixelsPerFrame;
    position.setValues(
      (_startTileX * tileSizePx + _moveDx * movedPx).toDouble(),
      (_startTileY * tileSizePx + _moveDy * movedPx).toDouble(),
    );

    if (_stepFrame >= _activeMovePlan.framesPerTile) {
      // Sync Party Model
      party.move(_targetTileX - party.x, _targetTileY - party.y);

      // Time, poison, encounters and scheduled events all hang off the
      // step itself (부록 D.4 ⑤) and live in `HDFieldRules`, reached
      // through the tile dispatcher — which of them apply depends on
      // what kind of tile was entered.
      final game = HDGameMain();
      if (_scriptMoveCompleter == null) {
        game.completeWalkingStep();
      } else {
        game.checkTileEvent(party.x, party.y);
      }

      _isMoving = false;
      party.isMoving = false;
      _stepFrame = 0;
      idle();

      if (_scriptMoveCompleter != null) {
        _scriptMoveCompleter?.complete();
        _scriptMoveCompleter = null;
      }

      if (party.x != _targetTileX || party.y != _targetTileY) {
        position.setValues(
          (party.x * tileSizePx).toDouble(),
          (party.y * tileSizePx).toDouble(),
        );
      }

      _checkInput();
    }
  }

  Future<void> _checkInput() async {
    final game = HDGameMain();
    final map = game.map;
    if ((map == null ||
            game.currentInputMode != HDInputMode.map ||
            game.isScriptRunning) &&
        _scriptMoveCompleter == null) {
      HDVirtualInputState().clearTaps();
      return;
    }

    int dx = 0;
    int dy = 0;

    if (_scriptMoveCompleter != null) {
      // Script-driven movement overrides joystick
      dx = _scriptDx;
      dy = _scriptDy;
    } else {
      JoystickMoveDirectional finalDirection = JoystickMoveDirectional.IDLE;
      // 짧게 누르고 뗀 방향 키도 한 걸음이다. 아직 누르고 있으면 그 키가 이긴다.
      final tapped = HDVirtualInputState().takeStepTap();
      if (_currentInput != null && _currentInput!.directional != JoystickMoveDirectional.IDLE) {
        finalDirection = _currentInput!.directional;
      } else {
        finalDirection = HDVirtualInputState().direction;
      }
      if (finalDirection == JoystickMoveDirectional.IDLE && tapped != null) {
        finalDirection = tapped;
      }

      if (finalDirection == JoystickMoveDirectional.IDLE) {
        _lastInteractedX = null;
        _lastInteractedY = null;
        return;
      }

      // Determine direction from input
      if (finalDirection == JoystickMoveDirectional.MOVE_LEFT) {
        dx = -1;
      } else if (finalDirection ==
          JoystickMoveDirectional.MOVE_RIGHT) {
        dx = 1;
      } else if (finalDirection ==
          JoystickMoveDirectional.MOVE_UP) {
        dy = -1;
      } else if (finalDirection ==
          JoystickMoveDirectional.MOVE_DOWN) {
        dy = 1;
      } else {
        return;
      }
    }

    // 1. Update facing immediately
    party.setFace(dx, dy);

    // Force Bonfire visual update
    if (dx > 0) lastDirection = Direction.right;
    if (dx < 0) lastDirection = Direction.left;
    if (dy > 0) lastDirection = Direction.down;
    if (dy < 0) lastDirection = Direction.up;

    // 2. Calculate next grid position
    int nextX = party.x + dx;
    int nextY = party.y + dy;

    // 3. Check Map Collision
    bool isPassable = true;
    int? tileIdAtNext;
    if (map != null) {
      if (nextX < 0 || nextX >= map.width || nextY < 0 || nextY >= map.height) {
        isPassable = false;
      } else {
        tileIdAtNext = map.getTile(nextX, nextY);
        if (!HDTileProperties.isUnitPassable(
          map.getUnit(nextX, nextY),
          walkOnWater: HDGameMain().party.walkOnWater,
        )) {
          isPassable = false;
        }
        if (!HDGameMain().isInsideWalkRange(nextX, nextY)) {
          isPassable = false;
        }
      }
    }

    // Log movement/interaction attempt
    if (map != null && tileIdAtNext != null) {
      final action = HDTileProperties.getUnitAction(map.getUnit(nextX, nextY));

      final String flags = action.debugTag;

      final currentLog = "MOVE: (${nextX.toString().padLeft(2)}, ${nextY.toString().padLeft(2)}) - id(${tileIdAtNext.toString().padLeft(2)}) [$flags]";
      if (flags.isNotEmpty && currentLog != _lastMoveLog) {
        print(currentLog);
        _lastMoveLog = currentLog;
      }
    }

    if (isPassable) {
      _lastInteractedX = null;
      _lastInteractedY = null;
      _activeMovePlan = _resolveMovePlan();
      _moveDx = dx;
      _moveDy = dy;
      _startTileX = party.x;
      _startTileY = party.y;
      _targetTileX = nextX;
      _targetTileY = nextY;
      _stepFrame = 0;
      _isMoving = true;
      party.isMoving = true;
      // Play running animation for direction
      _playDirectionAnimation(running: true);
    } else {
      // Ensure we show the new facing direction (Idle) immediately before triggering events!
      _playDirectionAnimation(running: false);

      // If blocked, check if it's an interactive tile (Talk, Sign, Enter)
      if (map != null) {
        final unit = map.getUnit(nextX, nextY);
        final action = HDTileProperties.getUnitAction(unit);
        final isOpening =
            unit != null &&
            HDTileProperties.isOpening(
              unit,
              effectiveGround: map.tileOverrides[unit.ixTile] ?? unit.ixTile,
            );
        if (action.isInteractive || isOpening) {
          // Only trigger if we haven't interacted with THIS tile in THIS press session
          if (_lastInteractedX != nextX || _lastInteractedY != nextY) {
            await HDGameMain().checkTileEvent(
              nextX,
              nextY,
              isInteraction: true,
            );
            _lastInteractedX = nextX;
            _lastInteractedY = nextY;
          }
        } else if (action == HDTileAction.water &&
            HDGameMain().isInsideWalkRange(nextX, nextY)) {
          if (_lastInteractedX != nextX || _lastInteractedY != nextY) {
            _lastInteractedX = nextX;
            _lastInteractedY = nextY;
            await HDFieldRules().refuseWater();
          }
        }
      }

      // If this was a script move, resolve it immediately since we can't move
      if (_scriptMoveCompleter != null) {
        _scriptMoveCompleter?.complete();
        _scriptMoveCompleter = null;
      }
    }
  }

  void _interactWithFacingTile() {
    int dx = 0;
    int dy = 0;
    switch (lastDirection) {
      case Direction.left:
        dx = -1;
        break;
      case Direction.right:
        dx = 1;
        break;
      case Direction.up:
        dy = -1;
        break;
      case Direction.down:
        dy = 1;
        break;
      default:
        return;
    }

    int targetX = party.x + dx;
    int targetY = party.y + dy;

    // Trigger manual interaction
    HDGameMain().checkTileEvent(targetX, targetY, isInteraction: true);
  }

  /// Forces the player to move via script, awaiting the completion of the physical movement
  Future<void> forceMove(int dx, int dy) async {
    // Only allow one script move at a time
    if (_scriptMoveCompleter != null) {
      await _scriptMoveCompleter!.future;
    }

    _scriptDx = dx;
    _scriptDy = dy;
    _scriptMoveCompleter = Completer<void>();

    // Trigger the movement logic
    _checkInput();

    return _scriptMoveCompleter!.future;
  }
}
