import 'dart:math' as math;
import '../language_text.dart';

import 'package:flutter/widgets.dart';

import '../../domain/window/episode_title_window.dart';
import '../../hd_config.dart';
import '../../application/language_settings.dart';
import 'title_frame.dart';

// VGA DAC channels in the Pascal routines range from 0 to 63.
Color _rgb(int r, int g, int b) => Color.fromARGB(
  255,
  (r * 255 / 63).round(),
  (g * 255 / 63).round(),
  (b * 255 / 63).round(),
);

const _black = Color(0xff000000);
const _cyan = Color(0xff55ffff);
const _yellow = Color(0xffffff55);
const _blessing = [
  '거친 황야의 대륙과 높은 산으로 둘러 싸인 대륙과 물속에 잠기고',
  '늪으로 덮히고 용암이 흐르는 대륙도  당신이 어쩔수 없이 거쳐야',
  '될 운명의 길입니다. 운명을 피하려 하지 마십시오.  당신 앞에는',
  '언제나 당신을 지켜보며 도와주는 내가 있고 당신의 신이 있고 당',
  '신의 동료들이 있습니다. 당신이 이 세계에 들어 오는 그 날이 바',
  '로 그 모든 운명을 지게 되는 시작임을 잊지 말기를 빕니다.',
];

/// Keep the original 640-pixel text layout centered inside the game frame.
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
  int _rowMs(int row) =>
      episode == 1 ? 14 * (row < 7 ? 150 : 110) + 400 : 16 * 150;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) title.advance();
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
    if (!title.isVisible) {
      _clock.stop();
      return;
    }
    _syncClock();
  }

  void _syncClock() {
    final phase = title.phase;
    if (_clockPhase == phase) return;
    _clockPhase = phase;
    _clock.duration = phase == TitlePhase.opening
        ? _openingDuration
        : const Duration(milliseconds: 5120);
    if (title.isVisible) {
      _clock.forward(from: 0);
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    title.removeListener(_onWindowChanged);
    _clock.dispose();
    super.dispose();
  }

  Widget _text(String s, Color color, {double size = 16, Color? shadow, TextAlign? align}) =>
      HDText(
        s,
        textAlign: align,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          inherit: false,
          fontFamily: title.phase == TitlePhase.creationIntro
              ? 'LoreCreation'
              : 'LoreTitle',
          fontFamilyFallback: const ['DungGeunMo', ...HDConfig.scriptFonts],
          fontSize: size,
          height: 1,
          color: color,
          shadows: shadow == null
              ? null
              : [Shadow(color: shadow, offset: const Offset(2, 1))],
        ),
      );

  static const _contentLeft = (HDConfig.gameScreenWidth - 640) / 2;

  Widget _at(num x, num y, Widget child) => Positioned(
    left: _contentLeft + x,
    top: y.toDouble(),
    right: HDLanguageSettings().selected.usesLocalizedLayout ? _contentLeft : null,
    child: child,
  );

  List<Widget> _logo(int step) {
    final scriptMode = HDLanguageSettings().selected.usesLocalizedLayout;
    if (myst && !scriptMode) {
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
    final s = switch (episode) {
      1 => '또다른 지식의 성전  제 1 부',
      2 => '다크 메이지 실리안 카미너스',
      _ => '비전 속으로',
    };
    return [
      _at(
        scriptMode ? 2 : 106,
        100 - step,
        _text(s, _rgb(step ~/ 2, step ~/ 4, step ~/ 2), size: 32, align: scriptMode ? TextAlign.center : null),
      ),
      _at(scriptMode ? 0 : 104, 98 - step, _text(s, _rgb(step, step ~/ 2, step), size: 32, align: scriptMode ? TextAlign.center : null)),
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
        right: 8,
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

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _black,
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: HDConfig.gameScreenWidth,
        height: HDConfig.gameScreenHeight,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final ms = (_clock.value * _clock.duration!.inMilliseconds).round();
            final showText = ms >= _logoMs;
            final gray = _rgb(15, 15, 15);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: title.advance,
              child: Stack(
                children: [
                  if (title.phase == TitlePhase.creationIntro)
                    ..._creationIntro(ms)
                  else ...[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: TitleFramePainter(
                          myst ? gray : _rgb(15, 5, 25),
                          true,
                        ),
                      ),
                    ),
                    ..._logo(math.min(60, ms ~/ (myst ? 16 : 10))),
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
                      if (!myst)
                        _at(
                          40,
                          110,
                          SizedBox(
                            width: 562,
                            height: 192,
                            child: CustomPaint(
                              painter: TitleFramePainter(gray, false),
                            ),
                          ),
                        ),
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
