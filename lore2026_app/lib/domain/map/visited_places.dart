typedef VisitedPlace = ({String title, int x, int y});

/// 실제로 통과한 입구. 좌표는 대륙별 엔진 좌표(0부터)다.
class VisitedPlaces {
  final _maps = <String, Map<(int, int), VisitedPlace>>{};

  List<VisitedPlace> on(String continent) =>
      _maps[continent]?.values.toList() ?? [];

  void record(String continent, int x, int y, String title) {
    final places = _maps.putIfAbsent(continent, () => {});
    places[(x, y)] = (title: title, x: x, y: y);
  }

  Map<String, dynamic> toJson() => {
    for (final e in _maps.entries)
      e.key: [
        for (final p in e.value.values) [p.x, p.y, p.title],
      ],
  };

  void restore(Object? data) {
    _maps.clear();
    if (data is! Map) return;
    for (final e in data.entries) {
      if (e.key is! String || e.value is! List) continue;
      for (final row in e.value as List) {
        if (row case [int x, int y, String title] when x >= 0 && y >= 0) {
          record(e.key as String, x, y, title);
        }
      }
    }
  }
}
