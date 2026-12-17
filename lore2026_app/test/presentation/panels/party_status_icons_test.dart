import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/presentation/panels/party_status_icons.dart';

void main() {
  testWidgets('초감각 방출, 투시 광선, 장화의 부상과 동작 줄이기', (tester) async {
    const kinds = [
      PartyStatusIconKind.extrasensory,
      PartyStatusIconKind.clairvoyance,
      PartyStatusIconKind.mindRead,
      PartyStatusIconKind.levitation,
      PartyStatusIconKind.waterWalk,
      PartyStatusIconKind.swampWalk,
    ];
    Future<void> show({bool active = true, bool reduce = false}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (final kind in kinds)
                RepaintBoundary(
                  key: ValueKey(kind),
                  child: PartyStatusIcon(kind: kind, active: active),
                ),
            ],
          ),
        ),
      );
    }

    Future<List<List<int>>> pixels() async {
      final result = <List<int>>[];
      for (final kind in kinds) {
        final box = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(ValueKey(kind)),
        );
        expect(box.size, const Size.square(16));
        final data = await tester.runAsync(() async {
          final image = await box.toImage();
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return bytes!.buffer.asUint8List();
        });
        result.add(data!);
      }
      return result;
    }

    List<int> rgba(List<int> icon, int x, int y) {
      final start = (16 * y + x) * 4;
      return icon.sublist(start, start + 4);
    }

    const delay = Duration(milliseconds: 140);
    await show();
    final before = await pixels();
    for (var tick = 1; tick <= 16; tick++) {
      await tester.pump(delay);
      final current = await pixels();
      final brain = current[0], eye = current[1], boot = current[3];
      // 세 줄기가 동시에 맨 윗줄을 한 프레임씩 찌른다.
      for (final x in [2, 7, 13]) {
        expect(rgba(brain, x, 0).last, tick % 8 == 4 ? 255 : 0);
      }
      if (tick == 4) {
        expect(
          brain.skip(3 * 16 * 4),
          isNot(equals(before[0].skip(3 * 16 * 4))),
        );
        expect(rgba(eye, 6, 7), isNot(equals(rgba(before[1], 6, 7))));
      }
      // 여섯 광선은 동시에 어두워졌다 원래 밝기로 돌아오며, 눈꺼풀은 고정된다.
      for (final (x, y) in [
        (2, 1),
        (7, 0),
        (13, 1),
        (2, 14),
        (7, 15),
        (13, 14),
      ]) {
        final bright = rgba(before[1], x, y)[1];
        if (tick == 8) expect(rgba(eye, x, y)[1], lessThan(bright));
        if (tick == 16) expect(rgba(eye, x, y)[1], bright);
      }
      expect(rgba(eye, 6, 3), rgba(before[1], 6, 3));
      // 연녹색 바람 두 줄기가 양 끝으로 빠져나가며 화면 밖에서 사라진다.
      final wind = <int>[];
      for (var x = 0; x < 8; x++) {
        for (final y in [11, 12]) {
          final pixel = rgba(boot, x, y);
          expect(rgba(boot, 15 - x, y), pixel);
          if (pixel.last == 0) continue;
          expect(pixel[1], greaterThan(pixel[2]));
          expect(pixel[1], greaterThan(pixel[0]));
          wind.add(x);
        }
      }
      expect(
        wind,
        const [
          [2, 3, 4],
          [1, 2, 3],
          [0, 1, 2],
          [0, 1],
          [0],
          <int>[],
          [4, 5, 6],
          [3, 4, 5],
        ][tick % 8],
      );
      // 바닥은 바람과 떨어진 한 줄로 고정된다.
      expect(boot.sublist(13 * 64, 15 * 64), everyElement(0));
      for (var x = 1; x < 15; x++) {
        expect(rgba(boot, x, 15).last, 255);
      }
      // 장화 전체는 한 칸만 이동하고 수면, 늪, 바닥은 고정된다.
      final offset = tick % 8 >= 4 ? 1 : 0;
      for (final i in [3, 4, 5]) {
        for (var y = 0; y < 11; y++) {
          // 양쪽 가장자리의 수초는 제외한다.
          final start = y * 64 + 8;
          expect(
            current[i].sublist(start, start + 48),
            y < offset
                ? List.filled(48, 0)
                : before[i].sublist(
                    start - offset * 64,
                    start - offset * 64 + 48,
                  ),
          );
        }
        final ground = i == 3 ? 15 : 11;
        expect(
          current[i].skip(ground * 64),
          equals(before[i].skip(ground * 64)),
        );
      }
      expect(current[2], equals(before[2]));
      if (tick == 16) expect(current, equals(before));
    }
    for (final active in [false, true]) {
      await show(active: active, reduce: active);
      final still = await pixels();
      await tester.pump(delay * 4);
      expect(await pixels(), equals(still));
    }
  });
}
