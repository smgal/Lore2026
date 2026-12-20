import 'dart:math' as math;

typedef HDCell = (int, int);

enum HDTelekinesisMotion { push, pull }

enum HDTelekinesisWeight { light, medium, heavy }

int telekinesisRange(int skill) => skill < 50 ? 2 : 4;

int telekinesisDistance(HDCell a, HDCell b) =>
    math.max((a.$1 - b.$1).abs(), (a.$2 - b.$2).abs());

/// 상대 위치에 따른 9×9 방향표의 계산식. 미리보기와 이동이 같은 값을 쓴다.
HDCell telekinesisDestination(
  HDCell origin,
  HDCell object,
  HDTelekinesisMotion motion,
) {
  final dx = object.$1 - origin.$1, dy = object.$2 - origin.$2;
  final ax = dx.abs(), ay = dy.abs();
  final direction = motion == HDTelekinesisMotion.push ? 1 : -1;
  return (
    object.$1 + (ax * 2 >= ay ? dx.sign * direction : 0),
    object.$2 + (ay * 2 >= ax ? dy.sign * direction : 0),
  );
}

/// CM2로 등록하는 물체. 스프라이트는 지도 L2의 B 타일을 사용한다.
class HDTelekineticObject {
  HDTelekineticObject({
    required this.id,
    required this.label,
    required this.weight,
    required this.key,
    required this.canPush,
    required this.canPull,
    required this.sprite,
    required this.start,
    required this.min,
    required this.max,
    required this.finish,
    required this.completedFlag,
    this.plate,
    this.underEvent = 0,
    HDCell? position,
  }) : position = position ?? start;

  final String id, label, completedFlag;
  final HDTelekinesisWeight weight;
  final bool key, canPush, canPull;
  final int sprite;
  final HDCell start, min, max, finish;
  final HDCell? plate;
  HDCell position;
  int underEvent;

  bool contains(HDCell cell) =>
      cell.$1 >= min.$1 &&
      cell.$1 <= max.$1 &&
      cell.$2 >= min.$2 &&
      cell.$2 <= max.$2;

  bool permits(int skill, HDTelekinesisMotion motion) {
    final minimum = switch (weight) {
      HDTelekinesisWeight.light => 10,
      HDTelekinesisWeight.medium => 70,
      HDTelekinesisWeight.heavy => 90,
    };
    if (skill < minimum) return false;
    return motion == HDTelekinesisMotion.push
        ? canPush
        : canPull && skill >= 30;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'weight': weight.index,
    'key': key,
    'push': canPush,
    'pull': canPull,
    'sprite': sprite,
    'start': [start.$1, start.$2],
    'min': [min.$1, min.$2],
    'max': [max.$1, max.$2],
    'finish': [finish.$1, finish.$2],
    'flag': completedFlag,
    'position': [position.$1, position.$2],
    'underEvent': underEvent,
    if (plate != null) 'plate': [plate!.$1, plate!.$2],
  };

  factory HDTelekineticObject.fromJson(Map json) {
    HDCell cell(String name) =>
        ((json[name] as List)[0] as int, (json[name] as List)[1] as int);
    return HDTelekineticObject(
      id: json['id'] as String,
      label: json['label'] as String,
      weight: HDTelekinesisWeight.values[json['weight'] as int],
      key: json['key'] == true,
      canPush: json['push'] == true,
      canPull: json['pull'] == true,
      sprite: json['sprite'] as int,
      start: cell('start'),
      min: cell('min'),
      max: cell('max'),
      finish: cell('finish'),
      completedFlag: json['flag'] as String,
      plate: json['plate'] == null ? null : cell('plate'),
      underEvent: json['underEvent'] as int? ?? 0,
      position: cell('position'),
    );
  }
}

class HDTelekinesisPlan {
  const HDTelekinesisPlan(
    this.object,
    this.motion,
    this.destination, {
    this.acquire = false,
  });
  final HDTelekineticObject object;
  final HDTelekinesisMotion motion;
  final HDCell destination;
  final bool acquire;
  String get label => acquire
      ? '직접 획득'
      : motion == HDTelekinesisMotion.push
      ? '밀기'
      : '당기기';
}

class HDTelekinesisPreview {
  HDTelekinesisPreview(this.plans);
  final List<HDTelekinesisPlan> plans;
  HDTelekineticObject? selected;
  HDTelekinesisPlan? chosen;
}
