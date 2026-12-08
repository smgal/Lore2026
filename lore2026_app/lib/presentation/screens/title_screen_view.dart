import 'package:flutter/widgets.dart';

import '../../application/title_flow.dart';
import '../../application/dev/dev_mode.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';
import 'title_frame.dart';
import 'title_replay_view.dart';

const _purple = Color(0xff3d1465);
const _gray = Color(0xff3d3d3d);
const _titleType = TextStyle(
  inherit: false,
  fontFamily: 'LoreTitle',
  fontFamilyFallback: ['DungGeunMo'],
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
  int _titleTaps = 0;

  Future<void> _tapTitle() async {
    final game = HDGameMain();
    final menu = game.activeMenu;
    if (menu == null ||
        menu.items.length < 2 ||
        menu.items[1] != HDTitleFlow.newGameLabel)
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
          listenable: game,
          builder: (context, _) {
            final menu = game.activeMenu;
            return Column(
              children: [
                const SizedBox(height: 56),
                GestureDetector(
                  onTap: _tapTitle,
                  child: Text(
                    HDTitleFlow.trilogyTitle,
                    textScaler: TextScaler.noScaling,
                    style: _titleType.copyWith(
                      fontSize: 32,
                      color: const Color(0xfff379f3),
                      shadows: const [
                        Shadow(color: Color(0xff793d79), offset: Offset(2, 2)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 42),
                SizedBox(
                  width: 562,
                  height: 280,
                  child: CustomPaint(
                    painter: const TitleFramePainter(_gray, false),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Expanded(child: TitleReplayView()),
                          Expanded(
                            child: menu != null
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: _TitleMenu(key: ObjectKey(menu), menu: menu),
                                  )
                                : _TitleMessages(game: game),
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
                        child: Text(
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

class _TitleMenu extends StatelessWidget {
  const _TitleMenu({super.key, required this.menu});
  final HDMenu menu;

  @override
  Widget build(BuildContext context) {
    final count = menu.enabledCount;
    return Center(
      child: SizedBox(
        width: 352,
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 670),
          tween: Tween(begin: 0, end: 1),
          builder: (context, t, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= count; i++)
                _row(i, (t - .10) / .31 * count, (t - .41) / .59 * count),
            ],
          ),
        ),
      ),
    );
  }

  // Draw every black offset first, then the shadow and foreground of each row.
  Widget _row(int index, double blackRows, double inkRows) {
    final label = '$index] ${menu.items[index]}';
    final selected = index == menu.selectedIndex;
    final black = blackRows - (index - 1);
    final ink = inkRows - (index - 1);
    Widget layer(double x, double y, double fraction, Color color) =>
        Positioned(
          left: x,
          top: y,
          child: Text(
            label.substring(0, (label.length * fraction.clamp(0, 1)).floor()),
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
              layer(5, 10, black, const Color(0xff000000)),
              layer(
                2,
                6,
                ink * 2,
                selected ? const Color(0xffaa5500) : _purple,
              ),
              layer(
                0,
                5,
                (ink - .5) * 2,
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
  const _TitleMessages({required this.game});
  final HDGameMain game;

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
                    for (final line in game.eventLogs)
                      Text.rich(
                        HDTextUtils.parseRichText(line, baseStyle: style),
                      ),
                  ],
                ),
              ),
            ),
            if (game.isWaitingForKey)
              Text(
                '계속하려면 누르십시오 ...',
                style: style.copyWith(color: const Color(0xffffff55)),
              ),
          ],
        ),
      ),
    );
  }
}
