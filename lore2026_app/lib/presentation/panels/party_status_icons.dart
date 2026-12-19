import 'dart:async';

import 'package:flutter/widgets.dart';

/// 일행 상황 패널(좌하단)에서 쓰는 16×16 도트 게임 아이콘 종류.
enum PartyStatusIconKind {
  gold,
  food,
  arrows,
  torch,
  levitation,
  waterWalk,
  swampWalk,
  mindRead,
  extrasensory,
  clairvoyance,
  weapon,
  shield,
  armour,
}

const _bootKinds = {
  PartyStatusIconKind.levitation,
  PartyStatusIconKind.waterWalk,
  PartyStatusIconKind.swampWalk,
};

/// 레트로 16×16 픽셀 그리드 기반의 게임 아이콘 위젯.
///
/// 기본 폰트(`DungGeunMo.ttf`)에 이모지 글리프가 없어 OS 이모지로 대체되는
/// 이질감을 피하고, 게임 도트 그래픽과 어우러지는 정수 격자 아이콘을 그린다.
/// [active]가 `false`이면 마법 효과 비활성(꺼짐)용 저채도 팔레트로 그린다.
class PartyStatusIcon extends StatelessWidget {
  const PartyStatusIcon({
    super.key,
    required this.kind,
    this.size = 16,
    this.active = true,
  });

  final PartyStatusIconKind kind;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final animated =
        active &&
        (_bootKinds.contains(kind) ||
            kind == PartyStatusIconKind.extrasensory ||
            kind == PartyStatusIconKind.clairvoyance) &&
        TickerMode.valuesOf(context).enabled &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return SizedBox.square(
      dimension: size,
      child: animated
          ? _AnimatedStatusIcon(kind: kind)
          : CustomPaint(
              painter: _PixelIconPainter(kind: kind, active: active),
            ),
    );
  }
}

/// 활성 아이콘만 140ms 간격으로 갱신한다. 게임 시간과 남은 걸음은 건드리지 않는다.
class _AnimatedStatusIcon extends StatefulWidget {
  const _AnimatedStatusIcon({required this.kind});
  final PartyStatusIconKind kind;

  @override
  State<_AnimatedStatusIcon> createState() => _AnimatedStatusIconState();
}

class _AnimatedStatusIconState extends State<_AnimatedStatusIcon> {
  late final Timer _timer;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 140), (timer) {
      setState(() => _frame = timer.tick % 16);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PixelIconPainter(
        kind: widget.kind,
        active: true,
        frame: _frame,
      ),
    ),
  );
}

class _PixelIconPainter extends CustomPainter {
  const _PixelIconPainter({
    required this.kind,
    required this.active,
    this.frame,
  });

  final PartyStatusIconKind kind;
  final bool active;
  final int? frame;
  static const _gaze = [0, 0, 1, 1, 0, 0, -1, -1];

  // 눈꺼풀은 고정하고 눈동자만 한 픽셀씩 옮긴다.
  int _sourceX(int x, int y) {
    if (frame == null ||
        kind != PartyStatusIconKind.clairvoyance ||
        y < 5 ||
        y > 10) {
      return x;
    }
    final left = y == 5 || y == 10 ? 6 : 5;
    final right = 15 - left;
    final step = _gaze[frame! ~/ 2];
    final inIris = x >= left && x <= right;
    final moved = x - step;
    return inIris || (moved >= left && moved <= right) ? moved : x;
  }

  // 눈동자와 뇌의 기존 8단계 속도는 유지하고 빛과 바람은 그 사이에도 움직인다.
  static const _pulse = [
    0.0,
    .04,
    .15,
    .31,
    .5,
    .69,
    .85,
    .96,
    1.0,
    .96,
    .85,
    .69,
    .5,
    .31,
    .15,
    .04,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final grid = _grids[kind]!;
    final palette = active ? _activePalettes[kind]! : _inactivePalettes[kind]!;
    final rows = grid.length;
    final cols = grid.first.length;
    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final paint = Paint()..isAntiAlias = false;

    void dot(int x, int y, Color color) {
      final left = (x * cellW).floorToDouble();
      final right = ((x + 1) * cellW).floorToDouble();
      final top = (y * cellH).floorToDouble();
      final bottom = ((y + 1) * cellH).floorToDouble();
      paint.color = color;
      canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), paint);
    }

    final tick = frame;
    final eye = kind == PartyStatusIconKind.clairvoyance;
    final brain = kind == PartyStatusIconKind.extrasensory;
    // 바닥은 그대로 두고 장화만 한 칸씩 오르내린다.
    final lowerBoot =
        tick != null && _bootKinds.contains(kind) && tick % 8 >= 4;
    for (var y = 0; y < rows; y++) {
      final drawY = lowerBoot && y < _boot.length ? y + 1 : y;
      final row = grid[y];
      for (var x = 0; x < cols; x++) {
        final ch = row[_sourceX(x, y)];
        if (ch == '.') continue;
        final base = palette[ch];
        if (base == null) continue;
        if (tick != null && brain) {
          if (ch == 's') {
            // 세 줄기가 동시에 바깥으로 한 칸 튀고 다음 프레임에 돌아온다.
            final direction = x < 5 ? -1 : (x > 10 ? 1 : 0);
            final phase = tick % 8;
            if (phase == 4) {
              dot(x + direction, y - 1, const Color(0xFFFFFFFF));
            } else {
              dot(x, y, phase == 3 ? base : const Color(0xFF5CCABC));
            }
            continue;
          }
          if (ch != 'o' &&
              (x - 2 * (tick ~/ 2)).abs() < 2 &&
              (x + y) % 3 == 0) {
            dot(x, y, const Color(0xFFFFFEDC));
            continue;
          }
        }
        // 눈꺼풀 바깥에 있는 여섯 줄기만 밝기를 바꾼다.
        if (tick != null && eye && (y < 3 || y > 12)) {
          dot(
            x,
            y,
            Color.lerp(base, const Color(0xFFB67C3D), .78 * _pulse[tick])!,
          );
        } else {
          dot(x, drawY, base);
        }
      }
    }

    if (kind == PartyStatusIconKind.levitation) {
      // 세 픽셀 길이의 바람이 양옆으로 빠져나간다. 끝에서만 한 칸 높인다.
      final tip = 4 - ((tick ?? 0) + 2) % 8;
      for (var i = 0; i < 3; i++) {
        final x = tip + i;
        if (x < 0) continue;
        final y = x < 2 ? 11 : 12;
        final color = palette[i == 2 ? 'm' : 'h']!;
        dot(x, y, color);
        dot(cols - 1 - x, y, color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.active != active ||
      oldDelegate.frame != frame;
}

const _boot = [
  '..ooooooo.......',
  '..oywwwyo.......',
  '..oibbbro.......',
  '...obbyro.......',
  '...oibybo.......',
  '...obbiroo......',
  '..oibbbiiyooo...',
  '..obbbbbbiiiyo..',
  '..okrrrbbbbbro..',
  '..ooooo.oooooo..',
];

const Map<PartyStatusIconKind, List<String>> _grids = {
  // 황금: 양각 무늬가 있는 금화
  PartyStatusIconKind.gold: [
    '.....oooooo.....',
    '...oohhhhbboo...',
    '..ohhbbbbbbmdo..',
    '.ohbbmmmmmmmbdo.',
    '.ohbmddddddmbdo.',
    'ohbmdmmmmmmdbmdo',
    'ohbmdmmhhmmdbmdo',
    'obmmdbhhhhbdbbdo',
    'obmmdmmbbmmdbbdo',
    'ombmdmmmmmmdbmdo',
    'ombbmddddddmbmdo',
    '.ombbmmmmmbbmdo.',
    '.oddmbbbbbbmddo.',
    '..oddddddddddo..',
    '...ooddddddoo...',
    '.....oooooo.....',
  ],

  // 식량: 덩어리 식빵
  PartyStatusIconKind.food: [
    '................',
    '.......oooooo...',
    '.....oossbbbbmo.',
    '...oobbmbbbmbbmo',
    '..ommmmmbmbbmbmo',
    '.ombsssbmmbbmmdo',
    'ombwwwwwbmmdmmdo',
    'omwwwwwwwbmdmdo.',
    'omswwswwsmmdddo.',
    '.omswwwwsmdmmdo.',
    '.omwwwwwwmdmddo.',
    '.omwswwswmddoo..',
    '.omswwwwsmoo....',
    '.ommbbbbmmo.....',
    '..oooooooo......',
    '................',
  ],

  // 화살: 강철 촉과 깃털
  PartyStatusIconKind.arrows: [
    '..............sh',
    '............ohhs',
    '..........ohhhsd',
    '...........ohsdo',
    '..........owkodo',
    '.........owko.o.',
    '........owko....',
    '.......owko.....',
    '......owko......',
    '.....owko.......',
    '.ogggwko........',
    'ogbiigo.........',
    'bibbigo.........',
    'gbgbbgo.........',
    '.obigo..........',
    '..gbo...........',
  ],

  // 마법의 횃불: 나무 자루 + 철제 받침 + 타오르는 불꽃
  PartyStatusIconKind.torch: [
    '................',
    '.......oo.......',
    '......orro......',
    '.....orryro.....',
    '....orryyyro....',
    '....orywwyro....',
    '....orywwyro....',
    '.....oryyro.....',
    '....oiiiiiko....',
    '.....okkkko.....',
    '......obdo......',
    '......obdo......',
    '......obdo......',
    '......obdo......',
    '......oooo......',
    '................',
  ],

  // 공중 부상은 장화 아래에 한 줄로 평평한 바닥을 그린다.
  PartyStatusIconKind.levitation: [
    ..._boot,
    '................',
    '................',
    '................',
    '................',
    '................',
    '.dddddddddddddd.',
  ],

  // 물 위를 걸을 때는 발밑에 파도와 포말을 그린다.
  PartyStatusIconKind.waterWalk: [
    ..._boot,
    '................',
    '......h......h..',
    '..hh.....hh.....',
    '.hhmm..hhmm..hh.',
    'hmddmhhmddmhhmmm',
    'mddodmmddoddmddo',
  ],

  // 늪 위를 걸을 때는 수초와 기포를 그린다.
  PartyStatusIconKind.swampWalk: [
    ..._boot,
    '.g............hh',
    '.g.g..h.......gm',
    'gg.g.hm..g....dg',
    '.gmg..d..g....gm',
    'mmggmmddggdmmggm',
    '.dkkddkkdddkkdd.',
  ],

  // 독심 A안. 상대가 말하지 않은 생각을 구름으로 나타낸다.
  PartyStatusIconKind.mindRead: [
    '.....oooooo.....',
    '...oohhhhhhoo...',
    '..ohwwwwwwwwho..',
    '.ohwwwwwwwwwwho.',
    'ohwwwwwwwwwwwwho',
    'ohwwwwwwwwwwwwho',
    'ohwbbwwbbwwbbwho',
    'ohwbbwwbbwwbbwho',
    '.ohwwwwwwwwwwho.',
    '..ohhhhhhhhhho..',
    '...oommmmmmoo...',
    '.....oooooo.....',
    '...oho..........',
    '...omo..........',
    '.oh.............',
    '................',
  ],

  // 초감각은 뇌의 주름을 따라 신호가 이동한다.
  PartyStatusIconKind.extrasensory: [
    '................',
    '...s...s....s...',
    '....s..s...s....',
    '......o..o......',
    '....ohhoohho....',
    '..oohwmoomwhoo..',
    '.ohhmhrohrmmwho.',
    '.ohrrrmoomhmrho.',
    'ohmrhhmoomrrhmho',
    'owmhhrrhomhhmrmo',
    'ohrrrmhromrrhhmo',
    '.omhhrmoohhmrmo.',
    '.ohrrmhoorrhmmo.',
    '..omhrrhorrrho..',
    '...oohhrohhoo...',
    '.....ooo.oo.....',
  ],

  // 투시는 눈동자가 좌우를 살핀다.
  PartyStatusIconKind.clairvoyance: [
    '.......yy.......',
    '..y....ww....y..',
    '...y........y...',
    '.....oooooo.....',
    '...oohhhhhhoo...',
    '..ohhhbbbbhhho..',
    '.ohwwbmmwmbwwho.',
    'ohwwwbmoombwwwho',
    'ohwwwbmoombwwwho',
    '.ohwwbmmrrbwwho.',
    '..ohhhbbbbhhho..',
    '...oohhhhhhoo...',
    '.....oooooo.....',
    '...y........y...',
    '..y....ww....y..',
    '.......yy.......',
  ],

  // 무기: 대각선 강철 검 + 황금 코등이
  PartyStatusIconKind.weapon: [
    '................',
    '...........ooo..',
    '..........ohso..',
    '.........ohsso..',
    '........ohsdo...',
    '.......ohsdo....',
    '......ohsdo.....',
    '.....ohsdo......',
    '...oohsdo.......',
    '..ogggdo........',
    '...oggo.........',
    '..okoggo........',
    '.okko.oo........',
    '.oko............',
    '..o.............',
    '................',
  ],

  // 방패: 금테 히터 실드
  PartyStatusIconKind.shield: [
    '................',
    '...oooooooooo...',
    '..oggggggggggo..',
    '..ogbbhbbbbbgo..',
    '..ogbhbbbbdbgo..',
    '..ogbbbbbbdbgo..',
    '..ogbbhbbbdbgo..',
    '...ogbbbbdbgo...',
    '...ogbbbbdbgo...',
    '....ogbbdbgo....',
    '.....ogdbgo.....',
    '......oggo......',
    '.......oo.......',
    '................',
    '................',
    '................',
  ],

  // 갑옷: 강철 흉갑 + 황금 허리띠
  PartyStatusIconKind.armour: [
    '................',
    '..ooo......ooo..',
    '.omhmoooooohmmo.',
    '.omhmmmmmmmmhmo.',
    '.oodmmhmmmmdmoo.',
    '...odmhmmmmdo...',
    '...odmmmmmdmo...',
    '...odmddddmdo...',
    '...odmggggmdo...',
    '...odmmmmmdmo...',
    '...odmdddddmo...',
    '...oooooooooo...',
    '................',
    '................',
    '................',
    '................',
  ],
};

const Map<PartyStatusIconKind, Map<String, Color>> _activePalettes = {
  PartyStatusIconKind.gold: {
    'o': Color(0xFF2B1A06),
    'd': Color(0xFFA86A12),
    'm': Color(0xFFE6A726),
    'b': Color(0xFFFFD859),
    'h': Color(0xFFFFF8C4),
  },
  PartyStatusIconKind.food: {
    'o': Color(0xFF261008),
    'd': Color(0xFF8C3918),
    'm': Color(0xFFD67728),
    'b': Color(0xFFFFB651),
    'w': Color(0xFFFFF1B3),
    's': Color(0xFFFFDA83),
  },
  PartyStatusIconKind.arrows: {
    'o': Color(0xFF0E1A2B),
    'h': Color(0xFFF0FAFF),
    's': Color(0xFF88CCFF),
    'd': Color(0xFF4278A8),
    'w': Color(0xFFF9BB65),
    'g': Color(0xFF198C89),
    'b': Color(0xFF42D6B0),
    'i': Color(0xFF7EB391),
    'k': Color(0xFF7A4A1E),
  },
  PartyStatusIconKind.torch: {
    'o': Color(0xFF261208),
    'r': Color(0xFFFF681C),
    'y': Color(0xFFFFD166),
    'w': Color(0xFFFFFCE0),
    'i': Color(0xFF9AB0CC),
    'k': Color(0xFF4E607A),
    'b': Color(0xFFC48242),
    'd': Color(0xFF7A471D),
  },
  PartyStatusIconKind.levitation: {
    'o': Color(0xFF101729),
    'd': Color(0xFF536558),
    'b': Color(0xFFC2743D),
    'm': Color(0xFF84CF99),
    'y': Color(0xFFFFE294),
    'w': Color(0xFFFFF6DB),
    'k': Color(0xFF4A2C29),
    'h': Color(0xFFBCF7BA),
    'i': Color(0xFFF6A354),
    'r': Color(0xFF7C412A),
  },
  PartyStatusIconKind.waterWalk: {
    'o': Color(0xFF101729),
    'd': Color(0xFF1956C5),
    'b': Color(0xFFC2743D),
    'm': Color(0xFF4BB3FF),
    'y': Color(0xFFFFE294),
    'w': Color(0xFFFFF6DB),
    'k': Color(0xFF4A2C29),
    'h': Color(0xFFEFFDFF),
    'i': Color(0xFFF6A354),
    'r': Color(0xFF7C412A),
  },
  PartyStatusIconKind.swampWalk: {
    'o': Color(0xFF101729),
    'd': Color(0xFF28855A),
    'b': Color(0xFFC2743D),
    'm': Color(0xFF60DF91),
    'y': Color(0xFFFFE294),
    'w': Color(0xFFFFF6DB),
    'k': Color(0xFF4A2C29),
    'g': Color(0xFFC5EB65),
    'h': Color(0xFFEBFFB2),
    'i': Color(0xFFF6A354),
    'r': Color(0xFF7C412A),
  },
  PartyStatusIconKind.mindRead: {
    'o': Color(0xFF180F2E),
    'm': Color(0xFFBA88FA),
    'b': Color(0xFF513389),
    'h': Color(0xFFE3C5FF),
    'w': Color(0xFFFFFEFB),
  },
  PartyStatusIconKind.extrasensory: {
    'o': Color(0xFF411831),
    'r': Color(0xFFDE507E),
    'm': Color(0xFFFF8DA5),
    'h': Color(0xFFFFB6C4),
    'w': Color(0xFFFFF6DD),
    's': Color(0xFF71FFF8),
  },
  PartyStatusIconKind.clairvoyance: {
    'o': Color(0xFF201630),
    'b': Color(0xFF3653B7),
    'h': Color(0xFFCECDFF),
    'w': Color(0xFFFFFEFC),
    'y': Color(0xFFFFD24D),
    'm': Color(0xFF52E5FF),
    'r': Color(0xFF477DD4),
  },
  PartyStatusIconKind.weapon: {
    'o': Color(0xFF0E182B),
    'h': Color(0xFFF2FAFF),
    's': Color(0xFF9AD0FF),
    'd': Color(0xFF4E82B4),
    'g': Color(0xFFFFD166),
    'k': Color(0xFFB5763C),
  },
  PartyStatusIconKind.shield: {
    'o': Color(0xFF0E182B),
    'g': Color(0xFFFFD166),
    'h': Color(0xFFDDF4FF),
    'b': Color(0xFF55AAFF),
    'd': Color(0xFF225CA8),
  },
  PartyStatusIconKind.armour: {
    'o': Color(0xFF0E182B),
    'h': Color(0xFFE8F4FF),
    'm': Color(0xFF8FA6C8),
    'd': Color(0xFF4C6285),
    'g': Color(0xFFFFD166),
  },
};

const Map<String, Color> _mutedSlate = {
  'o': Color(0xFF121A2B),
  'd': Color(0xFF26334A),
  'm': Color(0xFF394B6B),
  'b': Color(0xFF42567A),
  'h': Color(0xFF4B6187),
  'r': Color(0xFF2A3852),
  'y': Color(0xFF364866),
  'w': Color(0xFF44597D),
  'i': Color(0xFF435575),
  'k': Color(0xFF2B3850),
  'p': Color(0xFF3B4E70),
  'g': Color(0xFF3D4E6E),
  // 's' (외곽 마법 입자/파동)는 꺼짐 상태에서 생략해 ON/OFF 대비를 뚜렷하게 한다.
};

const Map<PartyStatusIconKind, Map<String, Color>> _inactivePalettes = {
  PartyStatusIconKind.gold: _mutedSlate,
  PartyStatusIconKind.food: _mutedSlate,
  PartyStatusIconKind.arrows: _mutedSlate,
  PartyStatusIconKind.torch: _mutedSlate,
  PartyStatusIconKind.levitation: _mutedSlate,
  PartyStatusIconKind.waterWalk: _mutedSlate,
  PartyStatusIconKind.swampWalk: _mutedSlate,
  PartyStatusIconKind.mindRead: _mutedSlate,
  PartyStatusIconKind.extrasensory: _mutedSlate,
  PartyStatusIconKind.clairvoyance: _mutedSlate,
  PartyStatusIconKind.weapon: _mutedSlate,
  PartyStatusIconKind.shield: _mutedSlate,
  PartyStatusIconKind.armour: _mutedSlate,
};
