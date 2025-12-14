import 'dart:typed_data';
import 'package:lore_2026/data/binary_serializable.dart';
import 'package:lore_2026/data/player.dart';
import 'package:lore_2026/data/types.dart';

class PartyAbility extends BinarySerializable {
  int magicTorch;
  int levitation;
  int walkOnWater;
  int walkOnSwamp;
  int mindControl;
  // etc... placeholders for other abilities
  bool canUseESP;
  bool canUseSpecialMagic;

  PartyAbility({
    this.magicTorch = 0,
    this.levitation = 0,
    this.walkOnWater = 0,
    this.walkOnSwamp = 0,
    this.mindControl = 0,
    this.canUseESP = false,
    this.canUseSpecialMagic = false,
  });

  @override
  int get binarySize => (5 * 8) + (2 * 1); // 42 bytes

  // Serialization for PartyAbility
  @override
  void writeToBuffer(ByteData buffer, int offset) {
    // Write 5 longs (Int64) - Assuming 8 bytes each
    buffer.setInt64(offset + 0, magicTorch, Endian.little);
    buffer.setInt64(offset + 8, levitation, Endian.little);
    buffer.setInt64(offset + 16, walkOnWater, Endian.little);
    buffer.setInt64(offset + 24, walkOnSwamp, Endian.little);
    buffer.setInt64(offset + 32, mindControl, Endian.little);

    // Write bools as Uint8 (1 byte each)
    buffer.setUint8(offset + 40, canUseESP ? 1 : 0);
    buffer.setUint8(offset + 41, canUseSpecialMagic ? 1 : 0);
  }

  @override
  void readFromBuffer(ByteData buffer, int offset) {
    magicTorch = buffer.getInt64(offset + 0, Endian.little);
    levitation = buffer.getInt64(offset + 8, Endian.little);
    walkOnWater = buffer.getInt64(offset + 16, Endian.little);
    walkOnSwamp = buffer.getInt64(offset + 24, Endian.little);
    mindControl = buffer.getInt64(offset + 32, Endian.little);
    canUseESP = buffer.getUint8(offset + 40) != 0;
    canUseSpecialMagic = buffer.getUint8(offset + 41) != 0;
  }

  factory PartyAbility.fromBuffer(ByteData buffer, int offset) {
    final ability = PartyAbility();
    ability.readFromBuffer(buffer, offset);
    return ability;
  }
}

class PlayerParty extends BinarySerializable {
  // Position
  Pos pos;
  Pos prevPos;
  // Facing direction vector
  Dir faced;

  // Stats
  int encounter;
  int maxEnemy;
  int food;
  int gold;

  // Abilities
  PartyAbility ability;

  // Members
  List<Player> members;

  PlayerParty({
    Pos? pos,
    Pos? prevPos,
    Dir? faced,
    this.encounter = 0,
    this.maxEnemy = 0,
    this.food = 0,
    this.gold = 0,
    PartyAbility? ability,
    List<Player>? members,
  }) : pos = pos ?? Pos(0, 0),
       prevPos = prevPos ?? Pos(0, 0),
       faced = faced ?? Dir(0, 1), // Default facing down
       ability = ability ?? PartyAbility(),
       members = members ?? [];

  // 10 longs * 8 bytes (x, y, xPrev, yPrev, xFaced, yFaced, encounter, maxEnemy, food, gold)
  static const int _headerSize = 10 * 8;

  @override
  int get binarySize {
    int size = _headerSize + ability.binarySize;
    // Members count (8 bytes)
    size += 8;
    // Members data
    for (final member in members) {
      size += member.binarySize;
    }
    return size;
  }

  void setFace(int dx, int dy) {
    if (dy != 0) {
      faced.dx = 0;
      faced.dy = dy.sign;
    } else if (dx != 0) {
      faced.dx = dx.sign;
      faced.dy = 0;
    }
  }

  void move(int dx, int dy) {
    prevPos.x = pos.x;
    prevPos.y = pos.y;
    pos.x += dx;
    pos.y += dy;
    setFace(dx, dy);
  }

  @override
  void writeToBuffer(ByteData buffer, int offset) {
    int currentOffset = offset;
    void writeLong(int value) {
      buffer.setInt64(currentOffset, value, Endian.little);
      currentOffset += 8;
    }

    writeLong(pos.x);
    writeLong(pos.y);
    writeLong(prevPos.x);
    writeLong(prevPos.y);
    writeLong(faced.dx);
    writeLong(faced.dy);
    writeLong(encounter);
    writeLong(maxEnemy);
    writeLong(food);
    writeLong(gold);

    // Ability
    ability.writeToBuffer(buffer, currentOffset);
    currentOffset += ability.binarySize;

    // Members
    // Write count
    buffer.setInt64(currentOffset, members.length, Endian.little);
    currentOffset += 8;

    // Write members
    for (final member in members) {
      member.writeToBuffer(buffer, currentOffset);
      currentOffset += member.binarySize;
    }
  }

  @override
  void readFromBuffer(ByteData buffer, int offset) {
    int currentOffset = offset;
    int readLong() {
      final value = buffer.getInt64(currentOffset, Endian.little);
      currentOffset += 8;
      return value;
    }

    pos.x = readLong();
    pos.y = readLong();
    prevPos.x = readLong();
    prevPos.y = readLong();
    faced.dx = readLong();
    faced.dy = readLong();
    encounter = readLong();
    maxEnemy = readLong();
    food = readLong();
    gold = readLong();

    ability.readFromBuffer(buffer, currentOffset);
    currentOffset += ability.binarySize;

    // Members
    int memberCount = buffer.getInt64(currentOffset, Endian.little);
    currentOffset += 8;

    members = [];
    for (int i = 0; i < memberCount; i++) {
      final member = Player();
      member.readFromBuffer(buffer, currentOffset);
      currentOffset += member.binarySize;
      members.add(member);
    }
  }

  factory PlayerParty.fromBytes(Uint8List bytes) {
    // Note: We can't access instance binarySize here easily without an instance,
    // so we rely on static calculation or assumed size if strictly validating.
    // For now, minimal validation.
    if (bytes.length < _headerSize) {
      // Minimum size for header
      throw FormatException(
        "Insufficient bytes for PlayerParty header. Expected at least $_headerSize, got ${bytes.length}",
      );
    }

    final buffer = ByteData.sublistView(bytes);
    final party = PlayerParty();
    party.readFromBuffer(buffer, 0);
    return party;
  }
}
