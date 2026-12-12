import 'package:flutter/material.dart';
import 'package:lore_world/lore_world.dart';

import '../../application/game_session.dart';
import '../../domain/game_option.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';

class _DescPalette {
  static const Color panelBg = Color(0xFF0B101D);
  static const Color panelBorder = Color(0xFF253456);
  static const Color divider = Color(0xFF1D2942);
  static const Color sectionHeader = Color(0xFF55FFFF);
  static const Color location = Color(0xFF55FFFF);
  static const Color coords = Color(0xFFF0F6FF);
  static const Color labelText = Color(0xFFDCE6F5);
  static const Color mutedText = Color(0xFF566685);
  static const Color cellBg = Color(0xFF0E1629);
  static const Color cellBorder = Color(0xFF1F2D4A);

  static const Color logBg = Color(0xFF070B14);
  static const Color logBorder = Color(0xFF1A243B);
  static const Color logText = Color(0xFFC8D4E6);
  static const Color logEmpty = Color(0xFF4B5A78);

  static const Color gold = Color(0xFFFFD166);
  static const Color food = Color(0xFF7CE8A6);
  static const Color arrows = Color(0xFF88CCFF);

  static const Color buffTorch = Color(0xFFFFD166);
  static const Color buffLevitate = Color(0xFF66E3FF);
  static const Color buffWater = Color(0xFF55AAFF);
  static const Color buffSwamp = Color(0xFF7CE8A6);
  static const Color buffMindRead = Color(0xFFC5B4E3);
  static const Color buffOffBg = Color(0xFF101726);
  static const Color buffOffBorder = Color(0xFF1F2A42);
  static const Color buffOffText = Color(0xFF4B5A78);

  static const Color learned = Color(0xFF55FFFF);
  static const Color unlearned = Color(0xFF4B5A78);
}

const double _bodyFontSize = HDConfig.consoleFontSize; // 16.0

const TextStyle _logStyle = TextStyle(
  fontFamily: 'DungGeunMo',
  color: _DescPalette.logText,
  fontSize: _bodyFontSize,
  height: HDConfig.consoleLineHeight,
);

const TextStyle _emptyLogStyle = TextStyle(
  fontFamily: 'DungGeunMo',
  color: _DescPalette.logEmpty,
  fontSize: _bodyFontSize,
  height: HDConfig.consoleLineHeight,
);

const TextStyle _resourceStyle = TextStyle(
  fontFamily: 'DungGeunMo',
  fontSize: _bodyFontSize,
  height: 1.0,
);

/// Bottom-left tab-less context pane (288×160).
///
/// Uses the entire area for whichever view is currently active
/// ([HDGameMain.infoPaneMode]), keeping all body text at 16px:
///  - [HDInfoPaneMode.partyStatus]: 1-page party overview — current map title
///    and live coordinates at the top, followed by gold/food/arrows, active
///    field effects, and (in Episode 3) the 4-race language grid.
///  - [HDInfoPaneMode.eventLog]: full-area scrollable event log, activated
///    automatically whenever a field event (`addLog(isDialogue: false)`) or
///    mirrored system `Notice` arrives.
class HDDescriptionPanel extends StatefulWidget {
  const HDDescriptionPanel({super.key});

  @override
  State<HDDescriptionPanel> createState() => _HDDescriptionPanelState();
}

class _HDDescriptionPanelState extends State<HDDescriptionPanel> {
  final ScrollController _controller = ScrollController();
  int _lastLineCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _maybeFollowBottom() {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final atBottom = (pos.maxScrollExtent - pos.pixels) < 4.0;
    if (atBottom) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.jumpTo(_controller.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = HDGameMain();
    final session = HDGameSession();

    return Container(
      width: HDConfig.inputPanelWidth,
      height: HDConfig.inputPanelHeight,
      decoration: BoxDecoration(
        color: _DescPalette.panelBg,
        border: Border.all(color: _DescPalette.panelBorder, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      child: ListenableBuilder(
        listenable: Listenable.merge([game, game.party, game.gameOption]),
        builder: (context, _) {
          final mode = game.infoPaneMode;
          final lines = game.progressLogs;

          if (lines.length != _lastLineCount) {
            _lastLineCount = lines.length;
            if (mode == HDInfoPaneMode.eventLog) {
              _maybeFollowBottom();
            }
          }

          return switch (mode) {
            HDInfoPaneMode.partyStatus => _PartyStatusView(
              party: game.party,
              session: session,
              option: game.gameOption,
            ),
            HDInfoPaneMode.eventLog => _EventLogView(
              controller: _controller,
              lines: lines,
            ),
          };
        },
      ),
    );
  }
}

class _PartyStatusView extends StatelessWidget {
  const _PartyStatusView({
    required this.party,
    required this.session,
    required this.option,
  });

  final HDParty party;
  final HDGameSession session;
  final HDGameOption option;

  @override
  Widget build(BuildContext context) {
    final world = party.world;
    if (world.episode == Episode.ep3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LocationStrip(party: party, session: session),
          const SizedBox(height: 4),
          _ResourceStrip(world: world),
          const SizedBox(height: 5),
          _BuffStrip(world: world),
          const SizedBox(height: 5),
          Expanded(child: _LanguageGrid(option: option)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LocationStrip(party: party, session: session),
        const SizedBox(height: 4),
        _ResourceStrip(world: world),
        const SizedBox(height: 6),
        Expanded(child: _EffectGrid(world: world)),
      ],
    );
  }
}

class _LocationStrip extends StatelessWidget {
  const _LocationStrip({required this.party, required this.session});

  final HDParty party;
  final HDGameSession session;

  @override
  Widget build(BuildContext context) {
    final title = session.mapInfo?.title;
    final location = (title != null && title.isNotEmpty)
        ? title
        : session.gameOption.mapName;
    final coords = '(${party.x + 1}, ${party.y + 1})';

    return Container(
      height: 22,
      padding: const EdgeInsets.only(bottom: 3),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: _DescPalette.divider, width: 1),
        ),
      ),
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (location.isNotEmpty) ...[
              Text(
                location,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  fontFamily: 'DungGeunMo',
                  color: _DescPalette.location,
                  fontSize: _bodyFontSize,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              coords,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontFamily: 'DungGeunMo',
                color: _DescPalette.coords,
                fontSize: _bodyFontSize,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceStrip extends StatelessWidget {
  const _ResourceStrip({required this.world});

  final LoreWorld world;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '황금 ${world.gold}',
                style: _resourceStyle.copyWith(color: _DescPalette.gold),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '식량 ${world.food}',
                style: _resourceStyle.copyWith(color: _DescPalette.food),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '화살 ${world.arrows}',
                style: _resourceStyle.copyWith(color: _DescPalette.arrows),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BuffStrip extends StatelessWidget {
  const _BuffStrip({required this.world});

  final LoreWorld world;

  @override
  Widget build(BuildContext context) {
    final buffs = world.buffs;
    return SizedBox(
      height: 22,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _BuffBadge(
            label: '횃불',
            active: world.torch > 0,
            activeColor: _DescPalette.buffTorch,
          ),
          _BuffBadge(
            label: '부상',
            active: buffs.canLevitate,
            activeColor: _DescPalette.buffLevitate,
          ),
          _BuffBadge(
            label: '수상',
            active: buffs.canWalkOnWater,
            activeColor: _DescPalette.buffWater,
          ),
          _BuffBadge(
            label: '늪',
            active: buffs.canWalkOnSwamp,
            activeColor: _DescPalette.buffSwamp,
          ),
          _BuffBadge(
            label: '독심',
            active: buffs.isMindReading,
            activeColor: _DescPalette.buffMindRead,
          ),
        ],
      ),
    );
  }
}

class _BuffBadge extends StatelessWidget {
  const _BuffBadge({
    required this.label,
    required this.active,
    required this.activeColor,
  });

  final String label;
  final bool active;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: active
            ? activeColor.withValues(alpha: 0.14)
            : _DescPalette.buffOffBg,
        border: Border.all(
          color: active ? activeColor : _DescPalette.buffOffBorder,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'DungGeunMo',
          fontSize: _bodyFontSize,
          height: 1.0,
          color: active ? activeColor : _DescPalette.buffOffText,
        ),
      ),
    );
  }
}

class _EffectGrid extends StatelessWidget {
  const _EffectGrid({required this.world});

  final LoreWorld world;

  @override
  Widget build(BuildContext context) {
    final b = world.buffs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          height: 14,
          child: Text(
            '마법 효과',
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              color: _DescPalette.sectionHeader,
              fontSize: 12,
              height: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _effectCell(
                '마법의 횃불',
                world.torch > 0,
                _DescPalette.buffTorch,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _effectCell(
                '공중 부상',
                b.canLevitate,
                _DescPalette.buffLevitate,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: _effectCell(
                '물 위를 걸음',
                b.canWalkOnWater,
                _DescPalette.buffWater,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _effectCell(
                '늪 위를 걸음',
                b.canWalkOnSwamp,
                _DescPalette.buffSwamp,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: _effectCell(
                '독심',
                b.isMindReading,
                _DescPalette.buffMindRead,
              ),
            ),
            const SizedBox(width: 4),
            const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ],
    );
  }

  Widget _effectCell(String label, bool active, Color activeColor) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: active
            ? activeColor.withValues(alpha: 0.14)
            : _DescPalette.buffOffBg,
        border: Border.all(
          color: active ? activeColor : _DescPalette.buffOffBorder,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: 'DungGeunMo',
            fontSize: _bodyFontSize,
            height: 1.0,
            color: active ? activeColor : _DescPalette.buffOffText,
          ),
        ),
      ),
    );
  }
}

class _LanguageGrid extends StatelessWidget {
  const _LanguageGrid({required this.option});

  final HDGameOption option;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          height: 14,
          child: Text(
            '종족 언어',
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              color: _DescPalette.sectionHeader,
              fontSize: 12,
              height: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: _raceCell(
                '오크',
                script: option.flag('ORC_SCRIPT'),
                speech: option.flag('ORC_SPEECH'),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _raceCell(
                '트롤',
                script: option.flag('TROLL_SCRIPT'),
                speech: option.flag('TROLL_SPEECH'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: _raceCell(
                '코볼트',
                script: option.flag('KOBOLD_SCRIPT'),
                speech: option.flag('KOBOLD_SPEECH'),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _raceCell(
                '드라콘',
                script: option.flag('DRACO_SCRIPT'),
                speech: option.flag('DRACO_SPEECH'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _raceCell(
    String name, {
    required bool script,
    required bool speech,
  }) {
    final any = script || speech;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: _DescPalette.cellBg,
        border: Border.all(color: _DescPalette.cellBorder, width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  name,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'DungGeunMo',
                    fontSize: _bodyFontSize,
                    height: 1.0,
                    color: any
                        ? _DescPalette.labelText
                        : _DescPalette.mutedText,
                  ),
                ),
              ),
            ),
          ),
          Text(
            '글',
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              fontSize: _bodyFontSize,
              height: 1.0,
              color: script ? _DescPalette.learned : _DescPalette.unlearned,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '말',
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              fontSize: _bodyFontSize,
              height: 1.0,
              color: speech ? _DescPalette.learned : _DescPalette.unlearned,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventLogView extends StatelessWidget {
  const _EventLogView({required this.controller, required this.lines});

  final ScrollController controller;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          height: 15,
          child: Text(
            '진행 기록',
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              color: _DescPalette.sectionHeader,
              fontSize: 12,
              height: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: _DescPalette.logBg,
              border: Border.all(color: _DescPalette.logBorder, width: 1),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: lines.isEmpty
                ? const Align(
                    alignment: Alignment.topLeft,
                    child: Text('기록 없음', style: _emptyLogStyle),
                  )
                : ListView.builder(
                    controller: controller,
                    physics: const ClampingScrollPhysics(),
                    itemCount: lines.length,
                    itemBuilder: (context, index) {
                      return Text.rich(
                        HDTextUtils.parseRichText(
                          lines[index],
                          baseStyle: _logStyle,
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
