import 'dart:typed_data';
import 'package:lore_2026/data/binary_serializable.dart';

enum Gender { male, female }

class Player extends BinarySerializable {
  int order;
  int gender; // 0: Male, 1: Female (mapped manually for binary safety)
  int class_;

  // Stats
  int strength;
  int mentality;
  int concentration;
  int endurance;
  int resistance;
  int agility;
  int luck;

  int ac;

  // Vitals
  int hp;
  int sp;
  int esp;
  int experience;

  List<int> accuracy; // size 3
  List<int> level; // size 3

  // Status
  int poison;
  int unconscious;
  int dead;

  // Equipment
  int weapon;
  int shield;
  int armor;

  // Power
  int powOfWeapon;
  int powOfShield;
  int powOfArmor;

  Player({
    this.order = 0,
    this.gender = 0,
    this.class_ = 0,
    this.strength = 0,
    this.mentality = 0,
    this.concentration = 0,
    this.endurance = 0,
    this.resistance = 0,
    this.agility = 0,
    this.luck = 0,
    this.ac = 0,
    this.hp = 0,
    this.sp = 0,
    this.esp = 0,
    this.experience = 0,
    List<int>? accuracy,
    List<int>? level,
    this.poison = 0,
    this.unconscious = 0,
    this.dead = 0,
    this.weapon = 0,
    this.shield = 0,
    this.armor = 0,
    this.powOfWeapon = 0,
    this.powOfShield = 0,
    this.powOfArmor = 0,
  }) : accuracy = accuracy ?? [0, 0, 0],
       level = level ?? [0, 0, 0];

  static const int _totalInts =
      1 +
      1 +
      1 + // order, gender, class
      7 + // stats
      1 + // ac
      4 + // vitals
      3 + // accuracy
      3 + // level
      3 + // status
      3 + // equipment
      3; // power

  // 30 ints * 8 bytes = 240 bytes
  static const int _binarySize = _totalInts * 8;

  @override
  int get binarySize => _binarySize;

  @override
  void writeToBuffer(ByteData buffer, int offset) {
    int currentOffset = offset;
    void writeLong(int value) {
      buffer.setInt64(currentOffset, value, Endian.little);
      currentOffset += 8;
    }

    writeLong(order);
    writeLong(gender);
    writeLong(class_);

    writeLong(strength);
    writeLong(mentality);
    writeLong(concentration);
    writeLong(endurance);
    writeLong(resistance);
    writeLong(agility);
    writeLong(luck);

    writeLong(ac);

    writeLong(hp);
    writeLong(sp);
    writeLong(esp);
    writeLong(experience);

    // Arrays (fixed size 3)
    for (int i = 0; i < 3; i++) {
      writeLong(accuracy.length > i ? accuracy[i] : 0);
    }
    for (int i = 0; i < 3; i++) {
      writeLong(level.length > i ? level[i] : 0);
    }

    writeLong(poison);
    writeLong(unconscious);
    writeLong(dead);

    writeLong(weapon);
    writeLong(shield);
    writeLong(armor);

    writeLong(powOfWeapon);
    writeLong(powOfShield);
    writeLong(powOfArmor);
  }

  @override
  void readFromBuffer(ByteData buffer, int offset) {
    int currentOffset = offset;
    int readLong() {
      final value = buffer.getInt64(currentOffset, Endian.little);
      currentOffset += 8;
      return value;
    }

    order = readLong();
    gender = readLong();
    class_ = readLong();

    strength = readLong();
    mentality = readLong();
    concentration = readLong();
    endurance = readLong();
    resistance = readLong();
    agility = readLong();
    luck = readLong();

    ac = readLong();

    hp = readLong();
    sp = readLong();
    esp = readLong();
    experience = readLong();

    accuracy = [readLong(), readLong(), readLong()];
    level = [readLong(), readLong(), readLong()];

    poison = readLong();
    unconscious = readLong();
    dead = readLong();

    weapon = readLong();
    shield = readLong();
    armor = readLong();

    powOfWeapon = readLong();
    powOfShield = readLong();
    powOfArmor = readLong();
  }
}
