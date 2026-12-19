part of 'simulator.dart';

void check(bool valid, String message) {
  if (!valid) throw FormatException(message);
}

class Policy {
  Policy(Json j)
    : opening = Opening.values.byName(j['opening'] ?? 'current'),
      mode = Mode.values.byName(j['mode'] ?? 'safety'),
      force = j['force'] ?? false,
      release = j['release'] ?? false,
      maxSteps = j['maxSteps'] ?? 20000,
      maxRounds = j['maxRounds'] ?? 500,
      response = j['response'] == null
          ? null
          : SurrenderResponse.values.byName(j['response']) {
    check(j.keys.every(toJson().containsKey), '알 수 없는 정책 또는 중복 선공 옵션');
    check(maxSteps > 0 && maxRounds > 0, '상한은 양수여야 합니다');
    check(
      (mode == Mode.finish) == (response != null),
      'finish에서만 항복 응답을 반드시 지정하세요',
    );
    check(!release || opening == Opening.current, '보내 주기는 current에서만 가능합니다');
  }
  final Opening opening;
  final Mode mode;
  final bool force, release;
  final int maxSteps, maxRounds;
  final SurrenderResponse? response;
  Json toJson() => {
    'opening': opening.name,
    'mode': mode.name,
    'force': force,
    'release': release,
    'maxSteps': maxSteps,
    'maxRounds': maxRounds,
    if (response != null) 'response': response!.name,
  };
}

void validate(BattleSetup s) {
  check(s.episode >= 1 && s.episode <= 3, '편 번호 오류');
  check(s.isRandomEncounter, '무작위 조우 전용입니다');
  check(!s.enemyActsFirst && !s.partyActsFirst, '선공은 policy.opening으로만 지정하세요');
  check(s.party.any((c) => !c.isAssistant), '정규 일행이 필요합니다');
  var last = -1;
  for (final c in s.party) {
    check(
      c.slot > last && c.slot <= assistantSeat,
      '중복, 범위 또는 순서 오류 좌석 ${c.slot}',
    );
    last = c.slot;
  }
  check(
    s.enemyKeys.isNotEmpty && s.enemyKeys.length <= maxEnemies,
    '적 정원 1~$maxEnemies',
  );
  for (final key in s.enemyKeys) {
    check(resolveEnemy(s.episode, key) != null, '${s.episode}부에 없는 적 $key');
  }
  for (final entry in s.enemyOverrides.entries) {
    check(entry.key >= 0 && entry.key < s.enemyKeys.length, '적 번호 오류');
    final distance = entry.value.distanceCells;
    check(distance == null || distance >= 1 && distance <= 3, '거리는 1~3칸');
  }
}

/// Expand a scene into independent experiments before running any seeds.
Map<String, Simulator> experiments(Json scene, Json config) {
  final base = BattleSetup.fromJson(scene['setup']);
  final policy = Policy(config['policy'] as Json);
  check(
    config.keys.every(
      const {
        'scene',
        'policy',
        'sizes',
        'formations',
        'assistant',
        'first',
        'count',
      }.contains,
    ),
    '실험 설정 키 오류',
  );
  check(
    base.enemyKeys.isEmpty &&
        base.enemyOverrides.isEmpty &&
        !base.enemyActsFirst &&
        !base.partyActsFirst,
    '장면에 이미 적 또는 선공 설정이 있습니다',
  );
  final regular = base.party.where((c) => !c.isAssistant).toList();
  final assistants = base.party.where((c) => c.isAssistant);
  check(
    base.party.map((c) => c.slot).toSet().length == base.party.length &&
        base.party.every((c) => c.slot >= 0 && c.slot <= assistantSeat),
    '장면 좌석 중복 또는 범위 오류',
  );
  final include = config['assistant'] as bool? ?? false;
  check(!include || assistants.isNotEmpty, '보조 일원 없음');
  final cases = <String, Simulator>{};
  for (final size in (config['sizes'] as List).cast<int>()) {
    check(size > 0 && size <= regular.length, '정규 일행 인원 오류 $size');
    for (final entry in (config['formations'] as Json).entries) {
      final keys = <String>[];
      final overrides = <String, Json>{};
      for (final group in (entry.value as List).cast<Json>()) {
        check(
          group.keys.every(
            const {'key', 'count', 'distance', 'override'}.contains,
          ),
          '적 설정 키 오류',
        );
        final n = group['count'] as int? ?? 1;
        check(n > 0 && n + keys.length <= maxEnemies, '적 정원 1~$maxEnemies');
        final data = <String, dynamic>{...?group['override'] as Json?};
        if (group.containsKey('distance')) {
          check(!data.containsKey('distanceCells'), '거리 중복');
          data['distanceCells'] = group['distance'];
        }
        check(
          data.keys.every(EnemyOverride.fromJson(data).toJson().containsKey),
          '적 덮어쓰기 키 오류',
        );
        for (var i = 0; i < n; i++) {
          overrides['${keys.length}'] = data;
          keys.add(group['key'] as String);
        }
      }
      final id = '$size-${entry.key}';
      check(!cases.containsKey(id), '중복 편성 $id');
      cases[id] = Simulator(
        BattleSetup.fromJson({
          ...base.toJson(),
          'party': [
            ...regular.take(size),
            if (include) ...assistants,
          ].map((c) => c.toJson()).toList(),
          'enemyKeys': keys,
          'enemyOverrides': overrides,
        }),
        policy,
      );
    }
  }
  check(cases.isNotEmpty, '빈 실험');
  return cases;
}
