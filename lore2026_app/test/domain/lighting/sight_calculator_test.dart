import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/domain/lighting/sight_calculator.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore_world/lore_world.dart';

LoreWorld _nightWorld({int day = 1, int hour = 22, int torch = 0}) {
  final mage = Member(
    name: '아크',
    gender: Gender.male,
    family: Family.mage,
    classId: ClassId.conjurer,
    level: 5,
    abilities: const [10, 10, 10, 10, 10, 10, 10, 10],
    skills: const [10, 10, 10, 10, 10, 10],
    hp: 100,
    mp: 100,
  );
  return LoreWorld(
    episode: Episode.ep3,
    seats: [mage, null, null, null, null, null],
    torch: torch,
    calendar: LoreCalendar(year: 673, month: 1, day: day, hour: hour),
  );
}

void main() {
  group('HDSightCalculator torch stacking & moonlight', () {
    test('마법의 횃불 중첩으로 시야 반경이 1→2→3→4 단계로 넓어지고 달빛은 변하지 않는다', () {
      final w = _nightWorld(day: 2, hour: 2, torch: 0);

      int range() => HDSightCalculator.sightRangeFor(
        world: w,
        mapType: HDTileProperties.TYPE_GROUND,
      );
      double moon() => HDSightCalculator.moonlightIntensity(
        world: w,
        mapType: HDTileProperties.TYPE_GROUND,
      );

      final day2Moon = HDSightCalculator.lunarIllumination(2);
      expect(day2Moon, lessThan(0.05));

      // 0: 기본 야간 반경 1
      expect(range(), 1);
      expect(moon(), closeTo(day2Moon, 1e-9));

      // 1~2: 반경 2
      w.castChange(0, 1);
      expect(w.torch, 1);
      expect(range(), 2);
      w.castChange(0, 1);
      expect(w.torch, 2);
      expect(range(), 2);

      // 3~4: 반경 3
      w.castChange(0, 1);
      expect(w.torch, 3);
      expect(range(), 3);
      w.castChange(0, 1);
      expect(w.torch, 4);
      expect(range(), 3);

      // 5+: 반경 4 (단, 2일의 달빛은 여전히 거의 없음 — 보름달처럼 밝아지지 않음)
      w.castChange(0, 1);
      expect(w.torch, 5);
      expect(range(), 4);
      expect(moon(), closeTo(day2Moon, 1e-9));
    });

    test('대형 횃불 사용 시 상한(5)까지 채워져 반경 4가 되고 동굴 바깥은 달빛 0.0을 유지한다', () {
      final w = _nightWorld(day: 15, hour: 22, torch: 0)..give(ItemKey.bigTorch);
      w.useConsumable(ItemKey.bigTorch, user: 0, rng: Random(1));

      expect(w.torch, 5);
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        4,
      );
      expect(
        HDSightCalculator.moonlightIntensity(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        0.0,
      );
      expect(
        HDSightCalculator.moonlightIntensity(
          world: w,
          mapType: HDTileProperties.TYPE_GROUND,
        ),
        1.0,
      );
    });

    test('성 내부·달빛 차단 맵·암흑 구역은 보름달과 횃불 5+여도 달빛이 0.0이다', () {
      final w = _nightWorld(day: 15, hour: 22, torch: 10);

      expect(
        HDSightCalculator.moonlightIntensity(
          world: w,
          mapType: HDTileProperties.TYPE_KEEP,
        ),
        0.0,
      );
      expect(
        HDSightCalculator.moonlightIntensity(
          world: w,
          mapType: HDTileProperties.TYPE_GROUND,
          mapAllowsMoonlight: false,
        ),
        0.0,
      );
      expect(
        HDSightCalculator.moonlightIntensity(
          world: w,
          mapType: HDTileProperties.TYPE_GROUND,
          darkZone: true,
        ),
        0.0,
      );
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_GROUND,
          darkZone: true,
        ),
        0,
      );
    });

    test('휴식하면 원작대로 (시간 ÷ 3 + 1)만큼 횃불이 줄어 시야가 4→3→2→1로 좁아진다', () {
      final w = _nightWorld(day: 1, hour: 20, torch: 5);
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        4,
      );

      // 1시간 휴식 → -(1 ~/ 3 + 1) = -1 → torch=4 (반경 3)
      w.rest(1, rng: Random(1));
      expect(w.torch, 4);
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        3,
      );

      // 3시간 더 휴식 → -2 → torch=2 (반경 2)
      w.rest(3, rng: Random(1));
      expect(w.torch, 2);
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        2,
      );

      // 3시간 더 휴식 → -2 → torch=0 (반경 1)
      w.rest(3, rng: Random(1));
      expect(w.torch, 0);
      expect(
        HDSightCalculator.sightRangeFor(
          world: w,
          mapType: HDTileProperties.TYPE_DEN,
        ),
        1,
      );
    });
  });
}
