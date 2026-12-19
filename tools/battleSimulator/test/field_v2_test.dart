import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';
import '../bin/sheet.dart' show read;

void main() {
  final data = read('sheets/field-v2.json.gz');
  final report = read('sheets/field-results-v2.json.gz');
  final rows = (data['rows'] as List).cast<Json>();
  final scenes = data['scenes'] as Json;
  Json find(String id) => rows.singleWhere((row) => row['id'] == id);

  test('v1과 독립된 장면·시드, 실제 편성 범위와 고정 입력 재생성', () {
    final v1 = Sheet(read('sheets/v1.json'));
    expect(scenes, hasLength(24));
    expect(rows.where((r) => r['control'] == true), hasLength(1));
    expect(rows, hasLength(scenes.length * draws + 1));
    expect(digest(freezeField(scenes, v1)), report['sheet']);
    expect(digest(data), report['sheet']);
    expect(
      report['sheet'],
      'cb081e5cdc22eb63421bde6c2d4087e79dc5d6291b589aeab90c9f407c55a5f0',
    );
    expect(
      digest(report['results']),
      '515010fd0d76168d570414d420571b50eaf4ac306d23c7ce38a79cd112b29ea4',
    );
  });

  test('개전·소환 예외와 50라운드 중단, 실제 앱 부상 사례 재생', () {
    for (final id in ['F07171', 'F11781', 'F12289', 'F09731', 'F00001']) {
      expect(evaluateField(data, find(id)), report['results'][id], reason: id);
    }
    final row = find('F07171');
    final trial = FieldTrial(
      row,
      fieldSetup(scenes['2-24'], row, Profile.base),
    );
    expect(trial.candidate, isTrue);
    expect(trial.sim.opening, Opening.enemy);
    final trace = trial.run(0, trace: true);
    expect(trace['seed'], 128681);
    expect(trace['status'], 'injury');
    expect(trace['injury']['hp'], 349);
    expect(trace['rounds'], 2);
    final immune = report['results']['F11781']['base'];
    expect(immune['candidate'], isFalse);
    expect(immune['initial'], contains('water_spirit'));
    expect(immune['runs'][0]['status'], 'manual50');
    final control = report['results']['F12289']['base'];
    expect(control.containsKey('initial'), isFalse);
    expect(control['runs'][3]['summoned'], contains('dark_sorcerer'));
    expect(control['runs'][3]['status'], 'win');
  });

  test('정규 일행의 절반 HP와 전력비 분모 0은 자동 허용 후보에서 제외', () {
    final row = find('F07171');
    FieldTrial trial(int hp, String key) => FieldTrial(
      row,
      BattleSetup(
        party: [
          CombatantSnapshot(
            slot: 0,
            name: 'A',
            hp: hp,
            maxHp: 100,
            level: 20,
            accuracy: 20,
            strength: 50,
            weaponPower: 100,
            skills: List.filled(6, 100),
          ),
        ],
        enemyKeys: [key],
        seed: 1,
        isRandomEncounter: true,
        enemyOverrides: {
          0: EnemyOverride(
            accuracyPhysical: key == 'orc_warrior' ? 1 : 0,
            castLevel: 0,
            physicalResistance: 0,
          ),
        },
      ),
    );
    final injured = trial(50, 'orc_warrior');
    expect(injured.power.ratio, greaterThan(3));
    expect(injured.current, isFalse);
    expect(injured.candidate, isFalse);
    expect(trial(51, 'orc_warrior').candidate, isTrue);
    final zero = trial(100, 'dark_sorcerer');
    expect(zero.initial, isEmpty);
    expect(zero.power.ratio, isNull);
    expect(zero.candidate, isFalse);
  });

  test('동일 표본의 양쪽 허용 집계, 사전 도주·예외와 대조군 분리', () {
    final stats = fieldSummary(data, report);
    for (final p in Profile.values) {
      int n(String key) => stats['${p.name}/$key']?['n'] ?? 0;
      expect(n('all'), p.name.startsWith('arrows') ? 4096 : 49152);
      expect(n('valid/all'), n('menu/all') - n('initial') - n('summoned'));
      expect(n('valid/current'), n('pair/both') + n('pair/currentOnly'));
      expect(n('valid/candidate'), n('pair/both') + n('pair/candidateOnly'));
      expect(
        n('valid/all'),
        n('valid/current') + n('pair/candidateOnly') + n('pair/neither'),
      );
    }
    expect(stats['control/summoned']['n'], 3);
    expect(stats['base/all']['retreated'], 1862);
    expect(stats['base/initial']['manual50'], 772);
    expect(stats['base/valid/current']['win'], 32746);
    expect(stats['base/valid/candidate']['win'], 35449);
    expect(stats['hp60/opening/enemy/candidate']['injury'], 7378);
    expect(stats['matchedHp/base']['n'], stats['matchedHp/hp60']['n']);
    expect(stats['matchedHp/base']['win'], 31223);
    expect(stats['matchedHp/hp60']['win'], 23369);
    expect(stats['hp60/firstRoundInjury/candidate']['n'], 7196);
  });
}
