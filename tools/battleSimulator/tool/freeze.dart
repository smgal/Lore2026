import 'dart:convert';
import 'dart:io';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_text/lore_battle_text.dart' show enemyName;
import 'package:lore_battle_simulator/simulator.dart';
import 'package:lore_battle_simulator/sheet.dart';

Json scene(String id) =>
    jsonDecode(File('examples/$id.json').readAsStringSync())['setup'];
final original = scene('3-12');
final parties = <String, Json>{}, enemies = <String, Json>{};
final rows = <Json>[];

// Controlled level changes preserve learned skills, class and equipment.
Json member(Json source, int slot, int level, Json edits) {
  final c = {
    ...source,
    'slot': slot,
    'rank': slot ~/ 2 + 1,
    'level': level,
    ...edits,
  };
  final hp = c['endurance'] * level * 10;
  final mpFactor = source['maxMp'] ~/ (source['level'] * source['mentality']);
  final mp = c['mentality'] * level * mpFactor;
  return {...c, 'hp': hp, 'maxHp': hp, 'mp': mp, 'maxMp': mp};
}

Json party(
  int n,
  int level,
  String composition, {
  int stats = 0,
  int attack = 0,
  int defence = 0,
  Json edits = const {},
}) {
  final order = switch (composition) {
    '기사' => [0, 0, 0, 0, 0],
    '마법사' => [3, 3, 3, 3, 3],
    '혼성' => [0, 3, 1, 4, 2],
    _ => [0, 1, 2, 3, 4],
  };
  final members = <Json>[];
  for (var i = 0; i < n; i++) {
    final c = original['party'][order[i]] as Json;
    final mage = c['family'] == 'mage';
    final skills = List<int>.from(c['skills']);
    if (mage && attack != 0) skills[0] = 80;
    members.add(
      member(c, i, level, {
        if (stats != 0)
          for (final k in [
            'strength',
            'mentality',
            'endurance',
            'accuracy',
            'agility',
            'resistance',
          ])
            k: c[k] + 3,
        if (attack != 0 && !mage) 'weaponPower': c['weaponPower'] + 25,
        if (defence != 0) 'ac': c['ac'] + 3,
        if (defence != 0 && !mage) 'shieldPower': 4,
        'skills': skills,
        ...edits,
      }),
    );
  }
  return {...original, 'party': members};
}

void add(
  String group,
  Json allies,
  String key,
  int n, {
  int ep = 3,
  int? level,
  int distance = 1,
  String mix = '장면',
  String variable = '기본',
  Json edits = const {},
  List<String>? keys,
}) {
  final enemy = {
    'episode': ep,
    'enemyKeys': keys ?? List.filled(n, key),
    'enemyOverrides': {
      for (var i = 0; i < n; i++)
        '$i': {
          'distanceCells': distance,
          if (level != null) 'level': level,
          ...edits,
        },
    },
  };
  final a = digest(allies).substring(0, 16), e = digest(enemy).substring(0, 16);
  parties[a] = allies;
  enemies[e] = enemy;
  final setup = BattleSetup.fromJson({...allies, ...enemy});
  final resolved = Battle(setup).enemies;
  rows.add({
    'id': 'T${(rows.length + 1).toString().padLeft(5, '0')}',
    'group': group,
    'party': a,
    'enemy': e,
    'mix': mix,
    'variable': variable,
    'episode': ep,
    'size': setup.party.length,
    'level': setup.party.first.level,
    'count': n,
    'enemyLevel': resolved.first.level,
    'species': setup.enemyKeys.toSet().map((k) => enemyName(ep, k)).join('+'),
    'allyPower': setup.party.fold<int>(0, (s, c) => s + c.level),
    'enemyPower': resolved.fold<int>(0, (s, c) => s + c.level),
  });
}

Json build() {
  // Full factorial. A single knight has no mixed-class counterpart.
  for (final size in [1, 2, 3, 4, 5]) {
    for (final level in [5, 10]) {
      for (final mix in ['기사', if (size > 1) '혼성']) {
        for (var mask = 0; mask < 8; mask++) {
          final p = party(
            size,
            level,
            mix,
            stats: mask & 1,
            attack: mask & 2,
            defence: mask & 4,
          );
          final label = [
            if (mask == 0) '기본',
            if (mask & 1 != 0) '능력',
            if (mask & 2 != 0) '공격',
            if (mask & 4 != 0) '방어',
          ].join('+');
          for (final key in ['orc_warrior', 'troll_necromancer']) {
            for (final l in [5, 10]) {
              for (var n = 1; n <= 8; n++) {
                add('교차', p, key, n, level: l, mix: mix, variable: label);
              }
            }
          }
        }
      }
    }
  }
  for (final ep in [1, 2, 3]) {
    for (final d in enemyTableFor(ep)) {
      for (final l in [null, 30]) {
        for (final size in [1, 5]) {
          add(
            '종별',
            party(size, l ?? 5, '장면'),
            d.key,
            1,
            ep: ep,
            level: l,
            variable: l == null ? '원본' : '동일 30',
          );
        }
      }
    }
  }
  for (final (ep, key) in [
    (1, 'orc'),
    (1, 'neo_necromancer'),
    (3, 'orc_warrior'),
    (3, 'troll_necromancer'),
  ]) {
    for (final l in [5, 10, 20, 30]) {
      for (final size in [1, 3, 5]) {
        for (final n in [1, 3, 5, 8]) {
          add('30레벨', party(size, l, '장면'), key, n, ep: ep, level: 30);
        }
      }
    }
  }
  for (final size in [1, 3, 5]) {
    for (final l in [3, 5, 7, 10, 20, 30]) {
      for (final n in [1, 3, 5, 8]) {
        for (final mix in ['장면', '기사', '마법사']) {
          add('성장', party(size, l, mix), 'orc_warrior', n, mix: mix);
        }
      }
    }
  }
  for (final k in [
    'strength',
    'mentality',
    'concentration',
    'endurance',
    'resistance',
    'agility',
    'accuracy',
    'luck',
    'ac',
    'weaponPower',
    'shieldPower',
  ]) {
    for (final v in switch (k) {
      'ac' => [0, 4, 8],
      'weaponPower' => [5, 55, 90],
      'shieldPower' => [0, 1, 5],
      _ => [10, 17, 24],
    }) {
      for (final key in ['orc_warrior', 'troll_necromancer']) {
        add(
          '개인 능력',
          party(1, 5, '기사', edits: {k: v}),
          key,
          5,
          variable: '$k $v',
          mix: '기사',
        );
      }
    }
  }
  for (final k in [
    'strength',
    'mentality',
    'endurance',
    'physicalResistance',
    'magicResistance',
    'agility',
    'accuracyPhysical',
    'accuracyMagic',
    'ac',
    'castLevel',
    'sp',
  ]) {
    for (final v in switch (k) {
      'castLevel' => [0, 3, 6],
      'ac' => [0, 3, 6],
      'sp' => [0, 5, 30],
      'physicalResistance' || 'magicResistance' => [0, 40, 80],
      _ => [5, 12, 19],
    }) {
      for (final key in ['orc_warrior', 'troll_necromancer']) {
        add(
          '적 능력',
          original,
          key,
          8,
          level: 8,
          variable: '$k $v',
          edits: {k: v},
        );
      }
    }
  }
  for (final skill in [0, 25, 50, 75, 100]) {
    for (final power in [15, 55, 90]) {
      for (final shield in [0, 1, 5]) {
        for (final block in [0, 50, 100]) {
          for (final n in [3, 8]) {
            add(
              '무기',
              party(
                1,
                5,
                '기사',
                edits: {
                  'skills': [skill, 45, 45, 0, block, 45],
                  'weaponPower': power,
                  'shieldPower': shield,
                },
              ),
              'orc_warrior',
              n,
              mix: '기사',
              variable: '검술 $skill 위력 $power 방패 $shield 숙련 $block',
            );
          }
        }
      }
    }
    for (final mp in [0, 40, 800]) {
      for (final resistance in [0, 50, 90]) {
        for (final n in [1, 3, 8]) {
          final p = party(
            1,
            5,
            '마법사',
            edits: {
              'skills': [skill, 0, 0, 0, 0, 0],
            },
          );
          p['party'][0]['mp'] = mp;
          add(
            '마법',
            p,
            'orc_warrior',
            n,
            mix: '마법사',
            variable: '기술 $skill MP $mp 저항 $resistance',
            edits: {'magicResistance': resistance},
          );
        }
      }
    }
  }
  for (final id in ['3-10', '3-12']) {
    for (final distance in [1, 2, 3]) {
      for (final arrows in [0, 3, 30]) {
        for (final hp in [51, 75, 100]) {
          final p = scene(id);
          final c = p['party'][0];
          c['hp'] = c['maxHp'] * hp ~/ 100;
          c['weaponKey'] = 'bow';
          c['weaponKind'] = 'shoot';
          c['weaponName'] = '활';
          c['shieldPower'] = 0;
          c['skills'][3] = 60;
          p['arrows'] = arrows;
          add(
            '자원',
            p,
            'orc_warrior',
            5,
            keys: [
              'orc_warrior',
              'orc_warrior',
              'orc_warrior',
              'orc_magic_user',
              'troll_necromancer',
            ],
            distance: distance,
            variable: '$id 거리 $distance 화살 $arrows HP $hp%',
          );
        }
      }
    }
  }
  for (final n in [1, 3, 5, 8]) {
    for (final size in [1, 3, 5]) {
      final p = scene('3-12');
      p['party'] = p['party'].take(size).toList();
      add('1차 재현', p, 'orc_warrior', n);
    }
  }
  return {
    'version': 1,
    'power': 'sumLevel-v1',
    'seeds': [for (var i = 1; i <= 20; i++) i],
    'policies': {
      for (final m in modes)
        m: Policy({
          'mode': m,
          'opening': 'normal',
          'force': true,
          if (m == 'finish') 'response': 'release',
        }).toJson(),
    },
    'catalogue': catalogue(),
    'parties': parties,
    'enemies': enemies,
    'rows': rows,
  };
}

void main(List<String> args) {
  final file = File(args.single);
  if (file.existsSync()) throw StateError('기존 시트를 덮어쓸 수 없습니다');
  final data = build();
  final sheet = Sheet(data);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(jsonEncode(data));
  print('${sheet.rows.length} ${sheet.hash}');
}
