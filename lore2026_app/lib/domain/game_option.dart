import 'package:flutter/foundation.dart';
import 'map/visited_places.dart';

/// 진행 상태 — 플래그와 변수, 그리고 지금 서 있는 맵이 무엇인지.
///
/// ## hadar2026_app 과 다른 점: 번호가 아니라 이름이다
///
/// 하다르 쪽은 `Flag::Set(51)` 처럼 번호를 쓰고, 이름은 `flag4ep1.cm2` 가
/// 붙여 준다. 그 방식은 include 를 빠뜨린 스크립트가 같은 번호를 다른 뜻으로
/// 쓰는 사고를 냈다(10 · 31 · 50). 로어 쪽 기획서는 처음부터 상태를
/// `ORC_KING_DEAD` · `MAIN_STAGE` 같은 **이름**으로 적어 두었으므로(부록 B)
/// 그 이름을 그대로 열쇠로 쓴다. 번호가 없으니 충돌도 없고, 세이브 파일을
/// 열면 무엇이 켜져 있는지 읽힌다.
class HDGameOption extends ChangeNotifier {
  HDGameOption();

  /// 켜진 플래그. **없는 이름은 꺼진 것이다** — 미리 선언할 필요가 없다.
  Map<String, bool> flags = {};

  /// 변수. 없는 이름은 0.
  Map<String, int> variables = {};
  Set<String> knownNpcIds = {};
  VisitedPlaces visitedPlaces = VisitedPlaces();

  int mapType = 0; // 0: TOWN, 1: KEEP, 2: GROUND, 3: DEN
  String scriptFile = "";

  /// `E3_Lore` — 세이브에서 돌아올 때 맵의 딸린 정보(유형·기본 타일)를
  /// 다시 찾는 열쇠.
  String mapName = "";

  bool flag(String name) => flags[name] ?? false;
  int variable(String name) => variables[name] ?? 0;

  /// 이름 기록이 없던 저장과 개발자 장면은 기존 이야기 진행으로 복원한다.
  void inferNpcKnowledge(int episode, int year) {
    final knowsLord = switch (episode) {
      1 =>
        variable('LORD_STAGE') > 0 ||
            flag('SWAMP_GATE_VOICE') ||
            flag('LAVAGATE_LORDAHN'),
      2 => true, // 1부의 주인공이 다시 알현한다.
      3 => year >= 674 || variable('MAIN_STAGE') > 0 || flag('PARDONED'),
      _ => false,
    };
    if (knowsLord) {
      knownNpcIds.add('lord_ahn');
    }
    switch (episode) {
      case 1:
        knownNpcIds.addAll([
          if (variable('LORD_STAGE') >= 2) 'canopus',
          if (flag('JR_ANTARES_MET')) ...['antares_jr', 'red_antares'],
          if (flag('MADJOE_JOINED')) 'mad_joe',
          if (flag('LASTDITCH_POLARIS_JOINED')) 'polaris',
          if (flag('RIGEL_MET')) 'rigel',
          if (flag('RED_ANTARES_TAUGHT') || flag('RED_ANTARES_JOINED'))
            'red_antares',
          if (flag('LOREHUNTER_JOINED')) 'lore_hunter',
          if (flag('SPICA_TAUGHT')) 'spica',
          if (flag('AE_MET') || flag('LAVAGATE_LORDAHN')) 'ancient_evil',
          if (flag('AE_MET') || flag('MUDDY_SEAL')) 'astral_mud',
          if (flag('PANZER_VIPER_DEAD')) 'panzer_viper',
          if (flag('DRACONIAN_JOINED')) 'draconian_scholar',
          if (flag('CREATOR_MET')) 'ahn_young_kie',
        ]);
      case 2:
        // 오프닝의 예언서와 전작의 동료들. 이번 모험의 합류 여부와 무관하다.
        knownNpcIds.addAll(const [
          'albireo', 'canopus', 'hercules', 'titan', 'merlin', 'betelgeuse',
          'polaris', 'genius_kie', 'regulus', 'lore_hunter', 'red_antares',
          'ahn_young_kie',
        ]);
        if (flag('JOINED_MERCURY')) knownNpcIds.add('mercury');
        if (flag('JOINED_MADJOE')) knownNpcIds.add('mad_joe');
        if (flag('GENIUSKIE_TALKED')) {
          knownNpcIds.addAll(['mephistopheles', 'asmodeus', 'moloch', 'belial']);
        }
        if (variable('LORD_STAGE') >= 7 ||
            flag('DOME_PAPYRUS_READ') || flag('TRIP_PAPYRUS')) {
          knownNpcIds.add('cyllian_caminus');
        }
      case 3:
        knownNpcIds.add('albireo'); // 새 게임을 시작하기 전에 읽은 편지.
        if (year >= 674 || variable('MAIN_STAGE') > 0) {
          knownNpcIds.add('canopus'); // 재판 직후의 감방 자기소개.
        }
        if (flag('MET_ANCIENT_EVIL') ||
            flag('KOBOLD_SKULL_WARNED') || variable('ALLEGIANCE') == 2) {
          knownNpcIds.add('ancient_evil');
        }
        if (flag('CAMINUS_RESOLVED') || variable('ALLEGIANCE') != 0) {
          knownNpcIds.add('caminus');
        }
        for (final (id, joined) in const [
          ('alcor', 'JOINED_ALCOR'),
          ('mizar', 'JOINED_MIZAR'),
          ('antares_jr', 'JOINED_ANTARES'),
          ('denebola', 'JOINED_DENEBOLA'),
          ('capella', 'JOINED_CAPELLA'),
          ('vega', 'JOINED_VEGA'),
          ('altair', 'JOINED_ALTAIR'),
          ('algol', 'JOINED_ALGOL'),
          ('proxima', 'JOINED_PROXIMA'),
          ('pollux', 'JOINED_POLLUX'),
          ('becrux', 'JOINED_BECRUX'),
        ]) {
          if (flag(joined)) knownNpcIds.add(id);
        }
    }
  }

  void refresh() {
    notifyListeners();
  }

  void reset() {
    flags = {};
    variables = {};
    knownNpcIds = {};
    visitedPlaces = VisitedPlaces();
    mapType = 0;
    scriptFile = "";
    mapName = "";
  }

  Map<String, dynamic> toJson() {
    return {
      // 꺼진 것은 적지 않는다 — 「한 번 켜지면 꺼지지 않는다」가 원칙이라
      // (부록 B) 꺼진 이름은 대개 `Flag::Reset` 의 흔적일 뿐이다.
      'flags': [
        for (final e in flags.entries)
          if (e.value) e.key,
      ],
      'variables': variables,
      'knownNpcIds': knownNpcIds.toList()..sort(),
      'visitedPlaces': visitedPlaces.toJson(),
      'mapType': mapType,
      'scriptFile': scriptFile,
      'mapName': mapName,
    };
  }

  factory HDGameOption.fromJson(Map<String, dynamic> json) {
    final option = HDGameOption();
    final rawFlags = json['flags'];
    if (rawFlags is List) {
      option.flags = {for (final name in rawFlags.whereType<String>()) name: true};
    }
    final rawVars = json['variables'];
    if (rawVars is Map) {
      option.variables = {
        for (final e in rawVars.entries)
          if (e.value is int) e.key.toString(): e.value as int,
      };
    }
    final rawNpcIds = json['knownNpcIds'];
    if (rawNpcIds is List) {
      option.knownNpcIds = rawNpcIds.whereType<String>().toSet();
    }
    option.mapType = json['mapType'] ?? 0;
    option.visitedPlaces.restore(json['visitedPlaces']);
    option.scriptFile = json['scriptFile'] ?? "";
    option.mapName = json['mapName'] ?? "";
    return option;
  }
}
