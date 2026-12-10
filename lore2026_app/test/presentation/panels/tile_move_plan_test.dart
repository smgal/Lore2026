import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/domain/map/tile_move_plan.dart';
import 'package:lore2026_app/hd_config.dart';

void main() {
  group('TileMovePlan', () {
    test('32px tile selects exact integer divisors across refresh rates', () {
      for (final hz in [30.0, 60.0, 75.0, 90.0, 120.0, 144.0, 240.0]) {
        final plan = TileMovePlan.resolve(
          tileSizePx: HDConfig.tileSizePx,
          refreshRateHz: hz,
          minMs: HDConfig.tileMoveMinMs,
          maxMs: HDConfig.tileMoveMaxMs,
          targetMs: HDConfig.tileMoveTargetMs,
        );
        expect(
          plan.framesPerTile * plan.pixelsPerFrame,
          HDConfig.tileSizePx,
          reason: 'hz=$hz must divide tileSizePx evenly',
        );
        expect(plan.pixelsPerFrame, greaterThan(0));
        expect(plan.framesPerTile, greaterThan(0));
      }
    });

    test('32px tile stays inside 120..200ms spec for standard refresh rates', () {
      final p60 = TileMovePlan.resolve(
        tileSizePx: 32,
        refreshRateHz: 60.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p60.framesPerTile, 8);
      expect(p60.pixelsPerFrame, 4);
      expect(p60.durationMs, closeTo(133.33, 0.1));

      final p90 = TileMovePlan.resolve(
        tileSizePx: 32,
        refreshRateHz: 90.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p90.framesPerTile, 16);
      expect(p90.pixelsPerFrame, 2);
      expect(p90.durationMs, closeTo(177.78, 0.1));

      final p120 = TileMovePlan.resolve(
        tileSizePx: 32,
        refreshRateHz: 120.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p120.framesPerTile, 16);
      expect(p120.pixelsPerFrame, 2);
      expect(p120.durationMs, closeTo(133.33, 0.1));

      final p240 = TileMovePlan.resolve(
        tileSizePx: 32,
        refreshRateHz: 240.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p240.framesPerTile, 32);
      expect(p240.pixelsPerFrame, 1);
      expect(p240.durationMs, closeTo(133.33, 0.1));
    });

    test('24px tile picks exact divisors of 24 (e.g. 8f@60Hz, 24f@120Hz)', () {
      final p60 = TileMovePlan.resolve(
        tileSizePx: 24,
        refreshRateHz: 60.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p60.framesPerTile, 8);
      expect(p60.pixelsPerFrame, 3);
      expect(p60.framesPerTile * p60.pixelsPerFrame, 24);

      final p120 = TileMovePlan.resolve(
        tileSizePx: 24,
        refreshRateHz: 120.0,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      expect(p120.framesPerTile, 24);
      expect(p120.pixelsPerFrame, 1);
      expect(p120.framesPerTile * p120.pixelsPerFrame, 24);
    });

    test('invalid refresh rate falls back safely to 60Hz', () {
      for (final badHz in [0.0, -60.0, double.nan, double.infinity]) {
        final plan = TileMovePlan.resolve(
          tileSizePx: 32,
          refreshRateHz: badHz,
          minMs: HDConfig.tileMoveMinMs,
          maxMs: HDConfig.tileMoveMaxMs,
          targetMs: HDConfig.tileMoveTargetMs,
        );
        expect(plan.refreshRateHz, 60.0);
        expect(plan.framesPerTile, 8);
        expect(plan.pixelsPerFrame, 4);
      }
    });
  });
}
