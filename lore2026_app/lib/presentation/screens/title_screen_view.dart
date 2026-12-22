import 'package:flutter/widgets.dart';
import '../language_text.dart';

import '../../application/dev/dev_mode.dart';
import '../../application/language_settings.dart';
import '../../application/title_flow.dart';
import '../../application/window_manager.dart';
import '../../domain/window/episode_title_window.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';
import 'title_frame.dart';
import 'title_replay_view.dart';

const _purple = Color(0xff3d1465);
const _gray = Color(0xff3d3d3d);
const _panelInset = 6.0;
const _panelGap = 12.0;
const _panelWidth = HDConfig.mapViewportWidth * 2 + _panelGap + _panelInset * 2;
const _titleType = TextStyle(
  inherit: false,
  fontFamily: 'LoreTitle',
  fontFamilyFallback: [
    'DungGeunMo',
    'LanguageMenuCjk',
    ...HDConfig.scriptFonts,
  ],
  fontSize: 16,
  height: 1,
);

class TitleScreenView extends StatefulWidget {
  const TitleScreenView({super.key, this.error});
  final String? error;

  @override
  State<TitleScreenView> createState() => _TitleScreenViewState();
}

class _TitleScreenViewState extends State<TitleScreenView> {
  late final _titleState = Listenable.merge([
    HDGameMain(),
    HDTitleFlow(),
    HDLanguageSettings(),
    HDWindowManager(),
  ]);
  int _titleTaps = 0;

  Future<void> _tapTitle() async {
    final game = HDGameMain();
    final menu = game.activeMenu;
    if (menu == null ||
        menu.items.length < 2 ||
        menu.items[1] != HDTitleFlow().newGameMenuLabel)
      return;
    if (++_titleTaps < 5) return;
    _titleTaps = 0;
    await HDDevMode().setEnabled(!HDDevMode().enabled);
    if (mounted) game.chooseMenu(menu, 0);
  }

  @override
  Widget build(BuildContext context) {
    final game = HDGameMain();
    return SizedBox(
      width: HDConfig.gameScreenWidth,
      height: HDConfig.gameScreenHeight,
      child: CustomPaint(
        painter: const TitleFramePainter(_purple, true),
        child: ListenableBuilder(
          listenable: _titleState,
          builder: (context, _) {
            final menu = game.activeMenu;
            final credits = HDTitleFlow().showingCredits;
            final episodeOpening = HDWindowManager().windows
                .whereType<HDEpisodeTitleWindow>()
                .any((window) => window.isVisible);
            return Column(
              children: [
                const SizedBox(height: 44),
                SizedBox(
                  width: _panelWidth,
                  child: CustomPaint(
                    painter: const _TitleOrnaments(),
                    child: Center(
                      child: GestureDetector(
                        onTap: _tapTitle,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: HDLanguageSettings().selected.isScriptMode ? _panelWidth - 160 : _panelWidth),
                          child: HDText(
                            HDTitleFlow().title,
                            textAlign: TextAlign.center,
                            softWrap: false,
                            textScaler: TextScaler.noScaling,
                            style: _titleType.copyWith(
                              fontSize: 32,
                              color: const Color(0xfff379f3),
                              shadows: const [
                                Shadow(
                                  color: Color(0xff793d79),
                                  offset: Offset(2, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: _panelWidth,
                  height: HDConfig.mapViewportHeight + 2 * _panelInset,
                  child: CustomPaint(
                    painter: const TitleFramePainter(_gray, false),
                    child: Padding(
                      padding: const EdgeInsets.all(_panelInset),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Visibility(
                            visible: !credits,
                            maintainState: true,
                            child: TickerMode(
                              enabled: !episodeOpening,
                              child: const SizedBox(
                                width: HDConfig.mapViewportWidth,
                                child: TitleReplayView(),
                              ),
                            ),
                          ),
                          if (!credits) const SizedBox(width: _panelGap),
                          Expanded(
                            child: menu != null
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: _TitleMenu(menu: menu),
                                  )
                                : _TitleMessages(
                                    game: game,
                                    lines: credits
                                        ? HDTitleFlow.creditsLines
                                        : game.eventLogs,
                                    converted: !credits,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (widget.error != null)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: SingleChildScrollView(
                        child: HDText(
                          widget.error!,
                          textAlign: TextAlign.center,
                          style: _titleType.copyWith(
                            color: const Color(0xffff5555),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TitleOrnaments extends CustomPainter {
  const _TitleOrnaments();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final y = (size.height / 4).floor() * 2.0;
    void band(double x, double dy, double width, Color color) {
      canvas.drawRect(Rect.fromLTWH(x, y + dy, width, 2), paint..color = color);
    }

    const light = Color(0xff793d79);
    const dark = Color(0xff280d42);
    void ornament() {
      band(0, 0, 70, dark);
      band(0, -2, 70, light);
      band(74, -4, 2, light);
      band(72, -2, 6, light);
      band(74, 0, 2, light);
      band(74, 2, 2, dark);
    }

    ornament();
    canvas.save();
    canvas.translate(size.width, 0);
    canvas.scale(-1, 1);
    ornament();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TitleOrnaments oldDelegate) => false;
}

class _TitleMenu extends StatelessWidget {
  const _TitleMenu({required this.menu});
  final HDMenu menu;

  @override
  Widget build(BuildContext context) {
    final count = menu.enabledCount;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 1; i <= count; i++) _row(i)],
      ),
    );
  }

  Widget _row(int index) {
    final label = '$index] ${menu.items[index]}';
    final selected = index == menu.selectedIndex;
    Widget layer(double x, double y, Color color) => Positioned(
      left: x,
      top: y,
      right: HDLanguageSettings().selected.usesLocalizedLayout ? 5 - x : null,
      child: HDText(
        label,
        original: menu.items[index].startsWith(HDLanguageSettings.menuHeading),
        textScaler: TextScaler.noScaling,
        softWrap: false,
        style: _titleType.copyWith(color: color),
      ),
    );
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: () => HDGameMain().chooseMenu(menu, index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => HDGameMain().chooseMenu(menu, index),
        child: SizedBox(
          height: 30,
          width: double.infinity,
          child: Stack(
            children: [
              layer(5, 10, const Color(0xff000000)),
              layer(2, 6, selected ? const Color(0xffaa5500) : _purple),
              layer(
                0,
                5,
                selected ? const Color(0xffffff55) : const Color(0xff5555ff),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleMessages extends StatelessWidget {
  const _TitleMessages({required this.game, required this.lines, required this.converted});
  final HDGameMain game;
  final List<String> lines;
  final bool converted;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: 'DungGeunMo',
      color: Color(0xffeeeeee),
      fontSize: 16,
      height: 1.2,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: game.isWaitingForKey ? game.dismissKeyWait : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in lines)
                      Text.rich(
                        HDTextUtils.parseRichText(line, baseStyle: style, converted: converted),
                        style: style,
                      ),
                  ],
                ),
              ),
            ),
            if (game.isWaitingForKey)
              HDText(
                '계속하려면 누르십시오 ...',
                style: style.copyWith(color: const Color(0xffffff55)),
              ),
          ],
        ),
      ),
    );
  }
}
