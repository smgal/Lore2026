import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:lore_2026/data/player_party.dart';

class PartyAvatar extends SimplePlayer with BlockMovementCollision {
  static const double tileSize = 24.0;
  final PlayerParty data;

  Vector2? _targetPosition;
  JoystickDirectionalEvent? _currentInput;
  bool _isMoving = false; // Internal moving state

  PartyAvatar(this.data)
    : super(
        position: Vector2(data.pos.x * tileSize, data.pos.y * tileSize),
        size: Vector2(tileSize, tileSize),
        animation: SimpleDirectionAnimation(
          idleRight: _loadAnimation(2), // Right
          runRight: _loadAnimation(2),
          idleLeft: _loadAnimation(3), // Left
          runLeft: _loadAnimation(3),
          idleUp: _loadAnimation(1), // Up
          runUp: _loadAnimation(1),
          idleDown: _loadAnimation(0), // Down
          runDown: _loadAnimation(0),
          enabledFlipX: false,
        ),
        initDirection: Direction.down,
        speed: 100, // Speed in pixels per second
      );

  static Future<SpriteAnimation> _loadAnimation(int index) async {
    final image = await Flame.images.load('lore_sprite_transparent.png');
    // Index 0: Down, 1: Up, 2: Right, 3: Left
    // Assuming horizontal strip layout
    final sprite = Sprite(
      image,
      srcPosition: Vector2(index * 24.0, 0),
      srcSize: Vector2(24, 24),
    );
    sprite.paint.filterQuality = FilterQuality.none;
    return SpriteAnimation.spriteList([sprite], stepTime: 1);
  }

  @override
  void onJoystickChangeDirectional(JoystickDirectionalEvent event) {
    _currentInput = event;
    // We do NOT call super.onJoystickChangeDirectional to avoid default movement
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (_isMoving && _targetPosition != null) {
      _moveTowardsTarget(dt);
    } else {
      _checkInput();
    }

    // FORCE CAMERA LOCK
    // To minimize hysteresis, we strictly prohibit the engine from "following" the player with its own logic.
    // We assume full manual control of the camera position.

    // 1. Disable Auto-Follow if active (Flame/Bonfire default typically uses a FollowBehavior)
    // We try to stop any active behaviors.
    try {
      gameRef.camera.stop();
    } catch (_) {}

    // 2. Calculate Exact Center
    final centerPosition = position + (size / 2);

    // 3. Direct Viewfinder Access (Flame Camera Component)
    // This sets the camera's focus point directly in world space.
    gameRef.camera.viewfinder.position = centerPosition;

    // 4. Ensure Anchoring is Center (Default is usually center, but just in case)
    gameRef.camera.viewfinder.anchor = Anchor.center;

    // 5. Legacy/Bonfire compatibility (Double Tap)
    // In some versions, camera.position is a proxy.
    gameRef.camera.position.setFrom(centerPosition);
  }

  double _moveAccumulator = 0.0;

  void _moveTowardsTarget(double dt) {
    if (_targetPosition == null) return;

    Vector2 direction = _targetPosition! - position;
    double distance = direction.length;

    // Optimize: if very close, just snap
    if (distance < 1.0 && _moveAccumulator < 1.0) {
      // Wait for accumulator or check if we are basically there?
      // Actually, if distance is 0, we are done.
    }

    double potentialStep = speed * dt;
    _moveAccumulator += potentialStep;

    while (_moveAccumulator >= 1.0) {
      if (position.distanceTo(_targetPosition!) < 0.5) {
        // Reached target
        position = _targetPosition!;

        // Sync Data when move complete
        int newX = (position.x / tileSize).round();
        int newY = (position.y / tileSize).round();
        data.move(newX - data.pos.x, newY - data.pos.y);

        _isMoving = false;
        _targetPosition = null;
        _moveAccumulator = 0.0;
        idle();
        _checkInput();
        return;
      }

      Vector2 moveDir = (_targetPosition! - position).normalized();
      // Ensure strictly integer direction for 4-way
      // normalized() might give 0.999... or 1.0.
      // Since we know we are axis aligned:
      if (moveDir.x.abs() > moveDir.y.abs()) {
        moveDir = Vector2(moveDir.x.sign, 0);
      } else {
        moveDir = Vector2(0, moveDir.y.sign);
      }

      position += moveDir; // Move exactly 1 pixel
      _moveAccumulator -= 1.0;

      _updateAnimation(moveDir);
    }
  }

  void _checkInput() {
    if (_currentInput == null ||
        _currentInput!.directional == JoystickMoveDirectional.IDLE) {
      return;
    }

    // Determine direction (4-way only)
    Vector2 direction = Vector2.zero();
    switch (_currentInput!.directional) {
      case JoystickMoveDirectional.MOVE_UP:
      case JoystickMoveDirectional.MOVE_UP_LEFT:
      case JoystickMoveDirectional.MOVE_UP_RIGHT:
        direction = Vector2(0, -1);
        data.setFace(0, -1);
        break;
      case JoystickMoveDirectional.MOVE_DOWN:
      case JoystickMoveDirectional.MOVE_DOWN_LEFT:
      case JoystickMoveDirectional.MOVE_DOWN_RIGHT:
        direction = Vector2(0, 1);
        data.setFace(0, 1);
        break;
      case JoystickMoveDirectional.MOVE_LEFT:
        direction = Vector2(-1, 0);
        data.setFace(-1, 0);
        break;
      case JoystickMoveDirectional.MOVE_RIGHT:
        direction = Vector2(1, 0);
        data.setFace(1, 0);
        break;
      default:
        return;
    }

    // Calculate target
    Vector2 nextPos = position + (direction * tileSize);

    _targetPosition = nextPos;
    _isMoving = true;
  }

  void _updateAnimation(Vector2 direction) {
    // Priority: dy first (1: Down, -1: Up), then dx (1: Right, -1: Left)
    if (direction.y > 0) {
      animation?.play(SimpleAnimationEnum.runDown); // Index 0
    } else if (direction.y < 0) {
      animation?.play(SimpleAnimationEnum.runUp); // Index 1
    } else if (direction.x > 0) {
      animation?.play(SimpleAnimationEnum.runRight); // Index 2
    } else if (direction.x < 0) {
      animation?.play(SimpleAnimationEnum.runLeft); // Index 3
    } else {
      // Default / Idle
      animation?.play(SimpleAnimationEnum.idleDown); // Index 0
    }
  }
}
