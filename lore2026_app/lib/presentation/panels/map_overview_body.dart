import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'dart:math' as math;
import '../language_text.dart';

import 'package:flutter/widgets.dart';
import 'package:lore_world/lore_world.dart';

import '../../domain/map/map_model.dart';
import '../../domain/map/overview_terrain.dart';
import '../../domain/map/visited_places.dart';
import '../../domain/window/map_overview_window_data.dart';

const _gold = Color(HDOverviewCell.partyColor);
final _ink = Color(HDOverviewCell.path.argb);

class HDMapOverviewBody extends StatefulWidget {
  const HDMapOverviewBody({super.key, required this.window});
  final HDMapOverviewWindow window;

  @override
  State<HDMapOverviewBody> createState() => _MapOverviewBodyState();
}

class _MapOverviewBodyState extends State<HDMapOverviewBody>
    with SingleTickerProviderStateMixin {
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..repeat(reverse: true);
  final _scroll = ScrollController();
  int? _lastSelection;
  static const _rowHeight = 38.0;

  @override
  void dispose() {
    _scroll.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final window = widget.window;
    final places = window.places;
    if (places != null && _lastSelection != window.selected) {
      _lastSelection = window.selected;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final top = window.selected * _rowHeight;
        final bottom = top + _rowHeight - _scroll.position.viewportDimension;
        if (top < _scroll.offset) {
          _scroll.jumpTo(top);
        } else if (bottom > _scroll.offset) {
          _scroll.jumpTo(bottom);
        }
      });
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: HDText(
                places == null
                    ? window.title
                    : LoreMessages.text(
                        "lore2026_app.lib.presentation.panels.map_overview_body.message.157d6e9040555dc7",
                        "{arg0} · 주변 지도",
                        {'arg0': window.title},
                      ),
                style: const TextStyle(color: _gold, fontSize: 14),
              ),
            ),
            GestureDetector(
              onTap: window.close,
              child: const HDText(
                '닫기',
                style: TextStyle(fontSize: 13, color: Color(0xffeeeeeb)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) {
                    return GestureDetector(
                      onTapUp: places == null
                          ? null
                          : (tap) {
                              final x =
                                  window.area.left +
                                  (tap.localPosition.dx *
                                          window.columns /
                                          box.maxWidth)
                                      .floor();
                              final y =
                                  window.area.top +
                                  (tap.localPosition.dy *
                                          window.rows /
                                          box.maxHeight)
                                      .floor();
                              window.select(
                                places.indexWhere((p) => p.x == x && p.y == y),
                              );
                            },
                      child: AnimatedBuilder(
                        animation: _blink,
                        builder: (_, _) => CustomPaint(
                          painter: _MapPainter(
                            area: window.area,
                            cells: window.cells,
                            partyX: window.partyX,
                            partyY: window.partyY,
                            lit: _blink.value > 0.5,
                            places: window.places,
                            selected: window.selected,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (places != null)
                SizedBox(
                  width: HDMapOverviewWindow.legendWidth.toDouble(),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const HDText(
                          '방문한 곳',
                          style: TextStyle(color: _gold, fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        if (places.isEmpty)
                          const HDText(
                            '없음',
                            style: TextStyle(
                              color: Color(0xffc3c4bf),
                              fontSize: 16,
                            ),
                          )
                        else ...[
                          Expanded(
                            child: ListView.builder(
                              controller: _scroll,
                              itemCount: places.length,
                              itemExtent: _rowHeight,
                              itemBuilder: (_, i) => GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => window.select(i),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: i == window.selected
                                              ? _gold
                                              : Color(
                                                  HDOverviewCell.entrance.argb,
                                                ),
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: HDText(
                                        places[i].title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          height: 1.1,
                                          color: i == window.selected
                                              ? _gold
                                              : const Color(0xffc3c4bf),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          HDText(
                            LoreMessages.text(
                              "lore2026_app.lib.presentation.panels.map_overview_body.message.9f48a5bae5e5b52b",
                              "일행 기준 {arg0}",
                              {
                                'arg0': window.directionTo(
                                  places[window.selected],
                                ),
                              },
                            ),
                            style: const TextStyle(color: _gold, fontSize: 14),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class HDBeholderEyeMap extends StatelessWidget {
  const HDBeholderEyeMap({
    super.key,
    required this.map,
    required this.kind,
    required this.partyX,
    required this.partyY,
  });

  final MapModel map;
  final MapKind kind;
  final int partyX;
  final int partyY;

  math.Rectangle<int> get visibleArea => kind == MapKind.field
      ? HDOverviewCell.continentArea(map, partyX, partyY)
      : HDOverviewCell.centeredArea(partyX, partyY);

  @override
  Widget build(BuildContext context) {
    final area = visibleArea;
    return Center(
      child: AspectRatio(
        aspectRatio: area.width / area.height,
        child: CustomPaint(
          painter: _MapPainter(
            area: area,
            cells: HDOverviewCell.fromMap(map, kind: kind, area: area),
            partyX: partyX,
            partyY: partyY,
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.area,
    required this.cells,
    required this.partyX,
    required this.partyY,
    this.lit = true,
    this.places,
    this.selected = 0,
  });

  final math.Rectangle<int> area;
  final List<HDOverviewCell> cells;
  final int partyX;
  final int partyY;
  final bool lit;
  final List<VisitedPlace>? places;
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = area.width, rows = area.height;
    final cw = size.width / columns, ch = size.height / rows;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows; y++) {
      final row = y * columns;
      for (var x = 0; x < columns;) {
        final terrain = cells[row + x];
        final start = x++;
        while (x < columns && cells[row + x] == terrain) {
          x++;
        }
        paint.color = Color(terrain.argb);
        canvas.drawRect(
          Rect.fromLTRB(start * cw, y * ch, x * cw, (y + 1) * ch),
          paint,
        );
      }
    }
    Offset center(int x, int y) =>
        Offset((x - area.left + 0.5) * cw, (y - area.top + 0.5) * ch);
    final party = center(partyX, partyY);
    final bounds = Offset.zero & size;
    final places = this.places;
    if (places != null) {
      for (var i = 0; i < places.length; i++) {
        final p = center(places[i].x, places[i].y);
        if (bounds.contains(p)) {
          final r = math.min(cw, ch) * 0.48;
          canvas.drawRect(
            Rect.fromCircle(center: p, radius: r),
            paint..color = _ink,
          );
          canvas.drawRect(
            Rect.fromCircle(center: p, radius: r - 1),
            paint
              ..color = i == selected
                  ? _gold
                  : Color(HDOverviewCell.entrance.argb),
          );
          canvas.drawRect(
            Rect.fromCircle(center: p, radius: r / 2),
            paint..color = _ink,
          );
        } else if (i == selected) {
          // 화면 밖 목적지는 일행에서 그 지점을 향하는 직선과 지도 가장자리의 교점에 표시한다.
          final d = (p - party) / (p - party).distance;
          final tx = d.dx == 0
              ? double.infinity
              : ((d.dx > 0 ? size.width : 0) - party.dx) / d.dx;
          final ty = d.dy == 0
              ? double.infinity
              : ((d.dy > 0 ? size.height : 0) - party.dy) / d.dy;
          final tip = party + d * (math.min(tx, ty) - 2);
          final base = tip - d * 10;
          final normal = Offset(-d.dy, d.dx) * 5;
          canvas.drawPath(
            Path()
              ..moveTo(tip.dx, tip.dy)
              ..lineTo(base.dx + normal.dx, base.dy + normal.dy)
              ..lineTo(base.dx - normal.dx, base.dy - normal.dy)
              ..close(),
            paint..color = _gold,
          );
        }
      }
    }
    if (lit) {
      final r = math.max(2.5, math.min(cw, ch) * 0.45);
      canvas.drawCircle(party, r + 1, paint..color = _ink);
      canvas.drawCircle(party, r, paint..color = _gold);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.area != area ||
      old.cells != cells ||
      old.partyX != partyX ||
      old.partyY != partyY ||
      old.lit != lit ||
      old.places != places ||
      old.selected != selected;
}
