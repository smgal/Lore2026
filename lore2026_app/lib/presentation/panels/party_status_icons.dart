import 'package:flutter/material.dart';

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
  weapon,
  shield,
  armour,
}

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
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PixelIconPainter(kind: kind, active: active),
      ),
    );
  }
}

class _PixelIconPainter extends CustomPainter {
  const _PixelIconPainter({required this.kind, required this.active});

  final PartyStatusIconKind kind;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = _grids[kind]!;
    final palette = active ? _activePalettes[kind]! : _inactivePalettes[kind]!;
    final rows = grid.length;
    final cols = grid.first.length;
    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final paint = Paint()..isAntiAlias = false;

    for (var y = 0; y < rows; y++) {
      final row = grid[y];
      final top = (y * cellH).floorToDouble();
      final bottom = ((y + 1) * cellH).floorToDouble();
      for (var x = 0; x < cols; x++) {
        final ch = row[x];
        if (ch == '.') continue;
        final color = palette[ch];
        if (color == null) continue;
        final left = (x * cellW).floorToDouble();
        final right = ((x + 1) * cellW).floorToDouble();
        paint.color = color;
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.active != active;
}

const Map<PartyStatusIconKind, List<String>> _grids = {
  // 황금: 겹쳐진 금화 두 닢
  PartyStatusIconKind.gold: [
    '................',
    '....oooooo......',
    '..oobbbbbboo....',
    '.obhhbbbbmbdo...',
    '.obhbmddmbbdo...',
    '.obmbdhbmmbdo...',
    '.obmbdhbmmbdo...',
    '.obmmbmmbmdooo..',
    '..obmmmmobbbboo.',
    '...ooooobhhbmdo.',
    '.......obhbmmbdo',
    '.......obmbbmbdo',
    '.......obmmbmdo.',
    '........odmmddo.',
    '.........ooooo..',
    '................',
  ],

  // 식량: 클래식 RPG 뼈 달린 구운 고기
  PartyStatusIconKind.food: [
    '................',
    '.......ooooo....',
    '.....oobbbbboo..',
    '....obbbmmbbbdo.',
    '...obbmmmmbbmdo.',
    '...obmmmmmmmmdo.',
    '...obmmmmmmmddo.',
    '...oodmmmmmmdoo.',
    '....ooodmdddoo..',
    '.....oowsooo....',
    '....oowso.......',
    '..ooowso........',
    '.owwwso.........',
    '.owswwo.........',
    '..oowwo.........',
    '....oo..........',
  ],

  // 화살: 대각선 강철 촉 + 깃털 화살
  PartyStatusIconKind.arrows: [
    '................',
    '.........oooooo.',
    '.........ohhhsso',
    '..........ohhddo',
    '.........owhhddo',
    '........owkooddo',
    '.......owko..oo.',
    '......owko......',
    '..oooowko.......',
    '.ohhswko........',
    '.osshko.........',
    '..oowhsooo......',
    '...owohhsso.....',
    '....ooossho.....',
    '.......ooo......',
    '................',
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

  // 공중 부상: 깃털 날개 + 떠오르는 기운 입자
  PartyStatusIconKind.levitation: [
    '................',
    '.........ooooo..',
    '.......oohhhmmo.',
    '.....oohhhmmddo.',
    '....ohhhmmdooo..',
    '...ohhhmmmdoo...',
    '..ohhhmmddoo....',
    '..ohmmmdooo.....',
    '..ohmmmdoo......',
    '...ommdo...s....',
    '....omo.........',
    '.....o..s..s....',
    '......s.........',
    '.........s......',
    '................',
    '................',
  ],

  // 물 위를 걸음: 흰 거품이 이는 푸른 파도
  PartyStatusIconKind.waterWalk: [
    '................',
    '................',
    '......ooooo.....',
    '....oohhhhho....',
    '...ohhhmmhhdo...',
    '..ohhmddo.oo....',
    '..ohmddo........',
    '..ohmdo..ooo....',
    '.oohmddohhhho...',
    '.ohmmmdohmmddo..',
    '.odmmmmmmdmmddo.',
    '.odddmmmdddmddo.',
    '..oddddddddddo..',
    '...oooooooooo...',
    '................',
    '................',
  ],

  // 늪 위를 걸음: 늪지 수초 + 올라오는 늪 기포
  PartyStatusIconKind.swampWalk: [
    '................',
    '..........oo....',
    '.........ohmo...',
    '..oooo....oo....',
    '.ohmmmo.........',
    '.ommddmo..ooo...',
    '..oodmmdohmmdo..',
    '....odmmdmddo...',
    '.....odmmdoo.oo.',
    '.....odmmdo.oho.',
    '..ooodmmddoo.oo.',
    '.ohmmddddmmho...',
    '.oddddddddddo...',
    '..oooooooooo....',
    '................',
    '................',
  ],

  // 독심: 신비로운 보랏빛 눈 + 정신 파동
  PartyStatusIconKind.mindRead: [
    '................',
    '.......s........',
    '...s.......s....',
    '.....oooooo.....',
    '...oommmmmmoo...',
    '..omhhddddhhmo..',
    '.omhdddppdddhmo.',
    '.omhddppppddhmo.',
    '.omhdddppdddhmo.',
    '..omhhddddhhmo..',
    '...oommmmmmoo...',
    '.....oooooo.....',
    '...s.......s....',
    '.......s........',
    '................',
    '................',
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
    'm': Color(0xFFCC5F2A),
    'b': Color(0xFFF09B52),
    'w': Color(0xFFF0EAE0),
    's': Color(0xFFB8AE9C),
  },
  PartyStatusIconKind.arrows: {
    'o': Color(0xFF0E1A2B),
    'h': Color(0xFFF0FAFF),
    's': Color(0xFF88CCFF),
    'd': Color(0xFF4278A8),
    'w': Color(0xFFC88B4A),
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
    'o': Color(0xFF0E2438),
    'd': Color(0xFF2688C4),
    'm': Color(0xFF66E3FF),
    'h': Color(0xFFE8FCFF),
    's': Color(0xFF9CF0FF),
  },
  PartyStatusIconKind.waterWalk: {
    'o': Color(0xFF0A1D3D),
    'd': Color(0xFF1D5CC4),
    'm': Color(0xFF55AAFF),
    'h': Color(0xFFE0F6FF),
  },
  PartyStatusIconKind.swampWalk: {
    'o': Color(0xFF0B2418),
    'd': Color(0xFF247A4C),
    'm': Color(0xFF58D488),
    'h': Color(0xFFC4FFE0),
  },
  PartyStatusIconKind.mindRead: {
    'o': Color(0xFF1B1030),
    'd': Color(0xFF7E5AC4),
    'm': Color(0xFFC5B4E3),
    'h': Color(0xFFF6F0FF),
    'p': Color(0xFF55FFFF),
    's': Color(0xFFC5B4E3),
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
  PartyStatusIconKind.weapon: _mutedSlate,
  PartyStatusIconKind.shield: _mutedSlate,
  PartyStatusIconKind.armour: _mutedSlate,
};
