import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../domain/window/episode_title_window.dart';

// VGA DAC channels in the Pascal routines range from 0 to 63.
Color _rgb(int r, int g, int b) => Color.fromARGB(
  255,
  (r * 255 / 63).round(),
  (g * 255 / 63).round(),
  (b * 255 / 63).round(),
);

const _black = Color(0xff000000);
const _white = Color(0xffffffff);
const _cyan = Color(0xff55ffff);
const _yellow = Color(0xffffff55);
const _blue = Color(0xff5555ff);
const _gray = Color(0xff555555);
const _blessing = [
  '거친 황야의 대륙과 높은 산으로 둘러 싸인 대륙과 물속에 잠기고',
  '늪으로 덮히고 용암이 흐르는 대륙도  당신이 어쩔수 없이 거쳐야',
  '될 운명의 길입니다. 운명을 피하려 하지 마십시오.  당신 앞에는',
  '언제나 당신을 지켜보며 도와주는 내가 있고 당신의 신이 있고 당',
  '신의 동료들이 있습니다. 당신이 이 세계에 들어 오는 그 날이 바',
  '로 그 모든 운명을 지게 되는 시작임을 잊지 말기를 빕니다.',
];

/// LOREHELP / DARKTITL / MYSTTITL draw into a 640×480 VGA screen.
class EpisodeTitleView extends StatefulWidget {
  const EpisodeTitleView({super.key, required this.window});
  final HDEpisodeTitleWindow window;

  @override
  State<EpisodeTitleView> createState() => _EpisodeTitleViewState();
}

class _EpisodeTitleViewState extends State<EpisodeTitleView>
    with SingleTickerProviderStateMixin {
  HDEpisodeTitleWindow get title => widget.window;
  int get episode => title.episode;
  bool get myst => episode == 3;
  late final AnimationController _clock;
  TitlePhase? _clockPhase;
  late Duration _openingDuration;

  // MYSTTITL scrolls the logo without delay. Allow one display frame per
  // pixel there, since the original speed depended on the graphics hardware.
  int get _logoMs => 61 * (myst ? 16 : 10);
  // Observed in the episode 1 recording from the cleared box at 5.17 s
  // to the completed menu at 5.83 s. Times are relative to entering the menu.
  static const _menuPaintMs = 670;
  int _rowMs(int row) =>
      episode == 1 ? 14 * (row < 7 ? 150 : 110) + 400 : 16 * 150;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            (title.phase == TitlePhase.opening ||
                title.phase == TitlePhase.creationIntro)) {
          title.advance();
        }
      });
    _bindWindow();
  }

  @override
  void didUpdateWidget(EpisodeTitleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.window != title) {
      oldWidget.window.removeListener(_onWindowChanged);
      _bindWindow();
    }
  }

  void _bindWindow() {
    var duration = _logoMs;
    for (var i = 0; i < title.lines.length; i++) {
      duration += _rowMs(i);
    }
    _openingDuration = Duration(milliseconds: duration);
    title.addListener(_onWindowChanged);
    _clockPhase = null;
    _syncClock();
  }

  void _onWindowChanged() {
    _syncClock();
    setState(() {});
  }

  void _syncClock() {
    final phase = title.phase;
    if (_clockPhase == phase) return;
    _clockPhase = phase;
    if (phase == TitlePhase.opening || phase == TitlePhase.creationIntro) {
      _clock.duration = phase == TitlePhase.opening
          ? _openingDuration
          : const Duration(milliseconds: 5120);
      _clock.forward(from: 0);
    } else if (phase == TitlePhase.menu && episode == 1) {
      _clock.duration = const Duration(milliseconds: _menuPaintMs);
      _clock.forward(from: 0);
    } else {
      _clock.duration = _openingDuration;
      _clock.stop();
    }
  }

  @override
  void dispose() {
    title.removeListener(_onWindowChanged);
    _clock.dispose();
    super.dispose();
  }

  Widget _text(String s, Color color, {double size = 16, Color? shadow}) =>
      Text(
        s,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          inherit: false,
          fontFamily: title.phase == TitlePhase.creationIntro
              ? 'LoreCreation'
              : 'LoreTitle',
          fontFamilyFallback: const ['DungGeunMo'],
          fontSize: size,
          height: 1,
          color: color,
          shadows: shadow == null
              ? null
              : [Shadow(color: shadow, offset: const Offset(2, 1))],
        ),
      );

  Widget _at(num x, num y, Widget child) =>
      Positioned(left: x.toDouble(), top: y.toDouble(), child: child);

  Widget _frame(
    double x,
    double y,
    double w,
    double h,
    Color fill, {
    bool bold = false,
  }) => Positioned(
    left: x,
    top: y,
    width: bold ? w : w + 1,
    height: bold ? h : h + 1,
    child: CustomPaint(painter: _Bevel(fill, bold)),
  );

  List<Widget> _logo(int step) {
    if (myst) {
      return [
        _at(
          85,
          100 - step,
          Opacity(
            opacity: step / 60,
            child: Image.asset(
              'assets/images/myst_title.png',
              width: 436,
              height: 66,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      ];
    }
    final s = episode == 1 ? '또다른 지식의 성전  제 1 부' : '다크 메이지 실리안 카미너스';
    return [
      _at(
        106,
        100 - step,
        _text(s, _rgb(step ~/ 2, step ~/ 4, step ~/ 2), size: 32),
      ),
      _at(104, 98 - step, _text(s, _rgb(step, step ~/ 2, step), size: 32)),
    ];
  }

  List<Widget> _scroll(int ms) {
    var row = 0;
    while (row < title.lines.length && ms >= _rowMs(row)) {
      ms -= _rowMs(row++);
    }
    if (row == title.lines.length) return [];
    final first = episode == 1;
    final delay = first && row >= 7 ? 110 : 150;
    // LOREHELP delays only steps 2..15, then makes two extra 200 ms moves.
    final step = first
        ? (ms < 14 * delay ? 2 + ms ~/ delay : 17 + (ms - 14 * delay) ~/ 200)
        : 1 + ms ~/ delay;
    final visible = first ? 7 : 8;
    final pitch = first ? 18 : 16;
    final bottom = myst ? 370 : 270;
    return [
      for (var age = 0; age <= math.min(visible, row); age++)
        if (title.lines[row - age].isNotEmpty && !(age == visible && step > 16))
          _at(
            71,
            bottom - step - age * pitch,
            _text(
              title.lines[row - age],
              age == 0 && step <= 16
                  ? _rgb(16 - step, 15 + step * 3, 15 + step * 3)
                  : age == visible
                  ? _rgb(step, 63 - step * 3, 63 - step * 3)
                  : _cyan,
            ),
          ),
    ];
  }

  // LORECRET.Display runs before the first name prompt.
  List<Widget> _creationIntro(int ms) {
    final step = (ms ~/ 20).clamp(0, 127);
    final frame = step < 64
        ? _rgb(step, 0, 32 - step ~/ 2)
        : _rgb(127 - step, 0, step - 64);
    final reveal = ((ms - 2560) ~/ 80).clamp(0, 31);
    const heading = '또다른 지식의 성전  제 1 부';
    const subtitle = '캐릭터 만들기 프로그램   제 1.5 탄';
    return [
      Positioned.fill(
        child: ColoredBox(color: _rgb(0, reveal ~/ 3, 31 - reveal ~/ 3)),
      ),
      for (final inset in [1.0, 3.0, 4.0, 6.0])
        Positioned(
          left: inset,
          right: inset - 1,
          top: inset,
          bottom: inset - 1,
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border.all(color: frame)),
          ),
        ),
      Positioned(
        left: 9,
        top: 150,
        width: 623,
        height: 4,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: frame)),
        ),
      ),
      if (ms >= 2560) ...[
        _at(96, 45, _text(heading, _rgb(reveal, 0, 31), size: 32)),
        _at(94, 35, _text(heading, _rgb(reveal * 2, 0, 31 + reveal), size: 32)),
        _at(169, 100, _text(subtitle, _rgb(0, reveal * 2, 31 + reveal))),
        _at(170, 100, _text(subtitle, _rgb(0, reveal * 2, 31 + reveal))),
      ],
    ];
  }

  bool _highlight(int i) =>
      (myst || title.cursorMoved) && title.selectedIndex == i;

  // OutHPrintXY writes the three black rows first. cHPrint then writes
  // the offset shadow and foreground of each row before starting the next.
  List<Widget> _firstMenu(int ms) {
    const blackStarts = [65, 148, 220, 275];
    const shadowStarts = [275, 430, 565, _menuPaintMs];
    const blueStarts = [350, 500, 620];
    String written(String text, int start, int end) {
      final count = (text.length * (ms - start) ~/ (end - start)).clamp(
        0,
        text.length,
      );
      return text.substring(0, count);
    }

    return [
      for (var i = 0; i < 3; i++) ...[
        _at(
          205,
          175 + i * 30,
          _text(
            written(title.choices[i + 1], blackStarts[i], blackStarts[i + 1]),
            _black,
          ),
        ),
        _at(
          202,
          171 + i * 30,
          _text(
            written(title.choices[i + 1], shadowStarts[i], blueStarts[i]),
            _highlight(i + 1) ? const Color(0xffaa5500) : _rgb(15, 5, 25),
          ),
        ),
        _at(
          200,
          170 + i * 30,
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => title.choose(i + 1),
            child: SizedBox(
              width: 340,
              height: 30,
              child: _text(
                written(
                  title.choices[i + 1],
                  blueStarts[i],
                  shadowStarts[i + 1],
                ),
                _highlight(i + 1) ? _yellow : _blue,
              ),
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _menu() => [
    for (var i = 1; i <= title.enabledCount; i++)
      _at(
        myst ? 230 : 205,
        (myst ? 260 : 175) + (i - 1) * (myst ? 20 : 30),
        _text(title.choices[i], _black),
      ),
    for (var i = 1; i <= title.enabledCount; i++)
      _at(
        myst ? 225 : 200,
        (myst ? 253 : 170) + (i - 1) * (myst ? 20 : 30),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => title.choose(i),
          child: SizedBox(
            width: 340,
            height: myst ? 20 : 30,
            child: _text(
              title.choices[i],
              _highlight(i) ? _yellow : _blue,
              shadow: _highlight(i)
                  ? const Color(0xffaa5500)
                  : const Color(0xff0000aa),
            ),
          ),
        ),
      ),
  ];

  List<Widget> _staff() => [
    Positioned.fill(child: ColoredBox(color: _rgb(10, 20, 40))),
    for (final (x, y, s, color) in const [
      (2, 1, '시나리오 & 프로그래밍 & 그래픽', _white),
      (3, 2, ': 안 영기', _yellow),
      (2, 4, '배경 음악 & 음향 효과', _white),
      (3, 5, ': 국내외의 실력있는 편곡자님들', _yellow),
      (3, 6, '       ( 이름은 잘 모름 )', _yellow),
      (2, 8, '도움을 주신분', _white),
      (3, 9, ': 안 영훈', _yellow),
    ])
      _at(x * 16 - 14, y * 32, _text(s, color, size: 32)),
    _at(
      40,
      400,
      _text('제작기간 : 1995 년 2 월 1 일 저녁부터     2 월 12 일 새벽까지', _yellow),
    ),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _black,
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 640,
        height: 480,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final menu = title.phase == TitlePhase.menu;
            final ms = (_clock.value * _clock.duration!.inMilliseconds).round();
            final showText = menu || ms >= _logoMs;
            final gray = _rgb(15, 15, 15);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: menu ? null : title.advance,
              child: Stack(
                children: [
                  if (title.phase == TitlePhase.creationIntro)
                    ..._creationIntro(ms)
                  else if (title.phase == TitlePhase.staff)
                    ..._staff()
                  else ...[
                    _frame(
                      0,
                      0,
                      639,
                      479,
                      myst ? gray : _rgb(15, 5, 25),
                      bold: true,
                    ),
                    ..._logo(menu ? 60 : math.min(60, ms ~/ (myst ? 16 : 10))),
                    if (showText) ...[
                      if (!myst)
                        for (var i = 0; i < _blessing.length; i++)
                          _at(
                            80,
                            330 + i * 20,
                            _text(
                              _blessing[i],
                              _yellow,
                              shadow: const Color(0xffaa5500),
                            ),
                          ),
                      if (!myst || menu)
                        _frame(
                          40,
                          myst ? 210 : 110,
                          561,
                          191,
                          episode == 1 && menu && ms < 65
                              ? _gray
                              : myst
                              ? _rgb(10, 10, 10)
                              : gray,
                        ),
                      if (menu)
                        ...(episode == 1 ? _firstMenu(ms) : _menu())
                      else
                        ..._scroll(ms - _logoMs),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Bevel extends CustomPainter {
  const _Bevel(this.fill, this.bold);
  final Color fill;
  final bool bold;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final box = bold ? size : Size(size.width - 1, size.height - 1);
    void edge(double inset, Color top, Color bottom) {
      final w = box.width - 2 * inset, h = box.height - 2 * inset;
      paint.color = top;
      canvas.drawRect(Rect.fromLTWH(inset, inset, w, 1), paint);
      canvas.drawRect(Rect.fromLTWH(inset, inset, 1, h), paint);
      paint.color = bottom;
      canvas.drawRect(Rect.fromLTWH(inset, inset + h - 1, w, 1), paint);
      canvas.drawRect(Rect.fromLTWH(inset + w - 1, inset, 1, h), paint);
    }

    if (!bold) canvas.drawRect(const Offset(1, 1) & box, paint..color = _black);
    canvas.drawRect(Offset.zero & box, paint..color = fill);
    edge(0, _white, _gray);
    if (bold) {
      edge(1, _white, _gray);
      edge(3, _gray, _white);
      edge(4, _gray, _white);
    } else {
      edge(1, _gray, _gray);
      edge(2, _white, _gray);
    }
  }

  @override
  bool shouldRepaint(_Bevel old) => old.fill != fill || old.bold != bold;
}
