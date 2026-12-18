import 'package:flutter/material.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' as wt;

import '../../application/game_session.dart';
import '../../domain/game_option.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../../utils/hd_text_utils.dart';
import 'map_overview_body.dart';
import 'party_status_icons.dart';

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
  static const Color buffExtrasensory = Color(0xFF55EBD7);
  static const Color buffClairvoyance = Color(0xFFB19AFF);
  static const Color buffOffBg = Color(0xFF0D1424);
  static const Color buffOffBorder = Color(0xFF1E2A42);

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
///    mirrored system `Notice` arrives during normal exploration.
///  - [HDInfoPaneMode.beholderEye]: live map with a walking countdown.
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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

          final pane = switch (mode) {
            HDInfoPaneMode.partyStatus => _PartyStatusView(
              party: game.party,
              session: session,
              option: game.gameOption,
            ),
            HDInfoPaneMode.characterStatus => _buildCharacterOrParty(
              game,
              session,
            ),
            HDInfoPaneMode.inventory => _InventoryView(
              world: game.party.world,
              tab: game.inventoryTab,
              onSelectTab: (tab) => game.showInfoPane(
                HDInfoPaneMode.inventory,
                inventoryTab: tab,
              ),
              onDiscardEquipment: game.openDiscardBackpackMenu,
            ),
            HDInfoPaneMode.eventLog => _EventLogView(
              controller: _controller,
              lines: lines,
            ),
            HDInfoPaneMode.beholderEye => _buildBeholderEye(game, session),
          };
          final buffs = game.party.world.buffs;
          if (!session.allowsSightPowers ||
              !buffs.hasSightPower ||
              (mode != HDInfoPaneMode.eventLog &&
                  mode != HDInfoPaneMode.beholderEye)) {
            return pane;
          }
          return Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: _sightSlots(buffs, compact: true),
              ),
              Expanded(child: pane),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBeholderEye(HDGameMain game, HDGameSession session) {
    final map = session.map;
    if (map == null || map.width == 0 || map.height == 0) {
      return _PartyStatusView(
        party: game.party,
        session: session,
        option: game.gameOption,
      );
    }
    return Column(
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '주시자의 눈',
                style: TextStyle(color: _DescPalette.gold, fontSize: 14),
              ),
            ),
            Text(
              '남은 ${game.beholderEyeSteps}걸음',
              style: const TextStyle(
                color: _DescPalette.labelText,
                fontSize: 14,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: _DescPalette.labelText,
                minimumSize: const Size(44, 28),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => game.showInfoPane(HDInfoPaneMode.eventLog),
              child: const Text('기록'),
            ),
          ],
        ),
        Expanded(
          child: HDBeholderEyeMap(
            map: map,
            kind: session.mapKind,
            partyX: game.party.x,
            partyY: game.party.y,
          ),
        ),
      ],
    );
  }

  Widget _buildCharacterOrParty(HDGameMain game, HDGameSession session) {
    final seat = game.infoPaneSeat;
    final member = seat != null ? game.party.world.member(seat) : null;
    if (member == null) {
      return _PartyStatusView(
        party: game.party,
        session: session,
        option: game.gameOption,
      );
    }
    return _CharacterStatusView(
      member: member,
      episode: game.party.world.episode,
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
    final isEp3 = world.episode == Episode.ep3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LocationStrip(party: party, session: session),
        const SizedBox(height: 4),
        _MagicEffectBar(world: world, allowSight: session.allowsSightPowers),
        const SizedBox(height: 4),
        _ResourceStrip(world: world, showBottomDivider: isEp3),
        if (isEp3) ...[
          const SizedBox(height: 4),
          Expanded(child: _LanguageGrid(option: option)),
        ] else
          const Spacer(),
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
  const _ResourceStrip({required this.world, this.showBottomDivider = false});

  final LoreWorld world;
  final bool showBottomDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 21,
      padding: const EdgeInsets.only(bottom: 3),
      decoration: showBottomDivider
          ? const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: _DescPalette.divider, width: 1),
              ),
            )
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: _ResourceCounter(
              iconKey: const Key('res_gold'),
              kind: PartyStatusIconKind.gold,
              value: world.gold,
              color: _DescPalette.gold,
              tooltip: '황금',
              alignment: Alignment.centerLeft,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: _ResourceCounter(
              iconKey: const Key('res_food'),
              kind: PartyStatusIconKind.food,
              value: world.food,
              color: _DescPalette.food,
              tooltip: '식량',
              alignment: Alignment.center,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: _ResourceCounter(
              iconKey: const Key('res_arrows'),
              kind: PartyStatusIconKind.arrows,
              value: world.arrows,
              color: _DescPalette.arrows,
              tooltip: '화살',
              alignment: Alignment.centerRight,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceCounter extends StatelessWidget {
  const _ResourceCounter({
    required this.iconKey,
    required this.kind,
    required this.value,
    required this.color,
    required this.tooltip,
    required this.alignment,
  });

  final Key iconKey;
  final PartyStatusIconKind kind;
  final int value;
  final Color color;
  final String tooltip;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 350),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            PartyStatusIcon(key: iconKey, kind: kind, size: 16),
            const SizedBox(width: 4),
            Text(
              '$value',
              maxLines: 1,
              softWrap: false,
              style: _resourceStyle.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

// 0~4, 5~14, 15~24, 25~34, 35~44, 45 이상. 1~4걸음은 빈 게이지에 아이콘만 켜진다.
int _stepGaugeLevel(int steps) => ((steps + 5) ~/ 10).clamp(0, 5);

List<Widget> _sightSlots(
  FieldBuffs buffs, {
  bool compact = false,
  bool allowed = true,
}) {
  final sense = allowed ? buffs.extrasensorySteps : 0;
  final sight = allowed ? buffs.clairvoyanceSteps : 0;
  return [
    if (!compact || sense > 0)
      _MagicEffectSlot(
        slotKey: const Key('buff_extrasensory'),
        kind: PartyStatusIconKind.extrasensory,
        tooltip: sense > 0 ? '초감각 (남은 걸음 $sense)' : '초감각 (꺼짐)',
        active: sense > 0,
        activeColor: _DescPalette.buffExtrasensory,
        gauge: _stepGaugeLevel(sense),
        compact: compact,
      ),
    if (!compact || sight > 0)
      _MagicEffectSlot(
        slotKey: const Key('buff_clairvoyance'),
        kind: PartyStatusIconKind.clairvoyance,
        tooltip: sight > 0 ? '투시 (남은 걸음 $sight)' : '투시 (꺼짐)',
        active: sight > 0,
        activeColor: _DescPalette.buffClairvoyance,
        gauge: _stepGaugeLevel(sight),
        compact: compact,
      ),
  ];
}

class _MagicEffectBar extends StatelessWidget {
  const _MagicEffectBar({required this.world, required this.allowSight});

  final LoreWorld world;
  final bool allowSight;

  @override
  Widget build(BuildContext context) {
    final b = world.buffs;
    final torch = world.torch;
    final mindRead = b.mindReadSteps;
    final swamp = b.swampWalk;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _MagicEffectSlot(
          slotKey: const Key('buff_torch'),
          kind: PartyStatusIconKind.torch,
          tooltip: torch > 0
              ? '마법의 횃불 (세기 $torch/${LoreWorld.torchLimit})'
              : '마법의 횃불 (꺼짐)',
          active: torch > 0,
          activeColor: _DescPalette.buffTorch,
          gauge: torch,
        ),
        _MagicEffectSlot(
          slotKey: const Key('buff_levitation'),
          kind: PartyStatusIconKind.levitation,
          tooltip: b.canLevitate
              ? '공중 부상 (적용 중) — 절벽·낭떠러지 추락 방지 (수면 불가)'
              : '공중 부상 (꺼짐) — 절벽·낭떠러지 추락 방지',
          active: b.canLevitate,
          activeColor: _DescPalette.buffLevitate,
        ),
        _MagicEffectSlot(
          slotKey: const Key('buff_water'),
          kind: PartyStatusIconKind.waterWalk,
          tooltip: b.canWalkOnWater ? '물 위를 걸음 (적용 중)' : '물 위를 걸음 (꺼짐)',
          active: b.canWalkOnWater,
          activeColor: _DescPalette.buffWater,
        ),
        _MagicEffectSlot(
          slotKey: const Key('buff_swamp'),
          kind: PartyStatusIconKind.swampWalk,
          tooltip: b.canWalkOnSwamp ? '늪 위를 걸음 (남은 걸음 $swamp)' : '늪 위를 걸음 (꺼짐)',
          active: b.canWalkOnSwamp,
          activeColor: _DescPalette.buffSwamp,
          gauge: _stepGaugeLevel(swamp),
        ),
        _MagicEffectSlot(
          slotKey: const Key('buff_mind_read'),
          kind: PartyStatusIconKind.mindRead,
          tooltip: mindRead > 0
              ? '독심 (남은 걸음 $mindRead/${FieldBuffs.mindReadDuration})'
              : '독심 (꺼짐)',
          active: mindRead > 0,
          activeColor: _DescPalette.buffMindRead,
          gauge: mindRead,
        ),
        ..._sightSlots(b, allowed: allowSight),
      ],
    );
  }
}

class _VerticalGauge extends StatelessWidget {
  const _VerticalGauge({required this.filled, required this.color});
  final int filled;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 1,
    children: [
      for (var i = 5; i >= 1; i--)
        ColoredBox(
          color: i <= filled ? color : const Color(0xFF34435C),
          child: const SizedBox(width: 6, height: 3),
        ),
    ],
  );
}

class _MagicEffectSlot extends StatelessWidget {
  const _MagicEffectSlot({
    required this.slotKey,
    required this.kind,
    required this.tooltip,
    required this.active,
    required this.activeColor,
    this.gauge,
    this.compact = false,
  });

  final Key slotKey;
  final PartyStatusIconKind kind;
  final String tooltip;
  final bool active;
  final Color activeColor;
  final int? gauge;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 350),
      child: Container(
        key: slotKey,
        width: 36,
        height: compact ? 23 : 30,
        decoration: BoxDecoration(
          color: active ? null : _DescPalette.buffOffBg,
          gradient: active
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    activeColor.withValues(alpha: 0.36),
                    activeColor.withValues(alpha: 0.14),
                  ],
                )
              : null,
          border: Border.all(
            color: active ? activeColor : _DescPalette.buffOffBorder,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(3),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.30),
                    blurRadius: 5,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      PartyStatusIcon(kind: kind, size: 16, active: active),
                      if (gauge != null) ...[
                        const SizedBox(width: 4),
                        _VerticalGauge(filled: gauge!, color: activeColor),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (gauge == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
                child: SizedBox(
                  height: 2,
                  child: ColoredBox(
                    color: active
                        ? activeColor.withValues(alpha: 0.85)
                        : Colors.transparent,
                  ),
                ),
              ),
          ],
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
          height: 13,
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

  Widget _raceCell(String name, {required bool script, required bool speech}) {
    final any = script || speech;
    return Container(
      height: 22,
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

class _CharacterStatusView extends StatelessWidget {
  const _CharacterStatusView({required this.member, required this.episode});

  final Member member;
  final Episode episode;

  static const double _statColW = 56;
  static const double _skillColW = 64;

  static const TextStyle _body16 = TextStyle(
    fontFamily: 'DungGeunMo',
    fontSize: _bodyFontSize,
    height: 1.0,
  );

  static String _genderShort(Gender g) => switch (g) {
    Gender.male => '남',
    Gender.female => '여',
    Gender.neutral => '중',
  };

  static String _skillTwoChar(Member m, int index) {
    final key = skillKey(m.family, m.classId, index);
    return switch (key) {
      'skill.slash' => '베기',
      'skill.chop' => '찍기',
      'skill.pierce' => '찌름',
      'skill.shoot' => '사격',
      'skill.shield' => '방패',
      'skill.bare' => '맨손',
      'skill.attack' => '공격',
      'skill.change' => '변화',
      'skill.cure' => '치료',
      'skill.special' => '특수',
      'skill.esp' => '초능',
      'skill.summon' => '소환',
      _ => wt.skillName(m, index, short: true),
    };
  }

  @override
  Widget build(BuildContext context) {
    final name = wt.memberName(member, episode: episode);
    final role = wt.className(member);
    final hasSkills =
        member.family == Family.fighter || member.family == Family.mage;
    final weaponName = wt.weaponNameOf(member);
    final shieldName = member.shield == null
        ? '없음'
        : wt.itemName(member.shield!);
    final armourName = member.armour == null
        ? '없음'
        : wt.itemName(member.armour!);

    return Column(
      key: const Key('character_status_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(name, role),
        const SizedBox(height: 3),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 컬럼 1: 8대 능력치 세로 배치 (8 × 16px = 128px)
              SizedBox(
                width: _statColW,
                child: Column(
                  children: [
                    _kvLine('체력', member.strength, _DescPalette.coords),
                    _kvLine('민첩', member.agility, _DescPalette.coords),
                    _kvLine('정신', member.mentality, _DescPalette.coords),
                    _kvLine('정확', member.accuracy, _DescPalette.coords),
                    _kvLine('집중', member.concentration, _DescPalette.coords),
                    _kvLine('행운', member.luck, _DescPalette.coords),
                    _kvLine('인내', member.endurance, _DescPalette.coords),
                    _kvLine('저항', member.resistance, _DescPalette.coords),
                  ],
                ),
              ),
              _verticalDivider(),
              // 컬럼 2: 6대 기술치 세로 배치 (보조 일원은 비워 둔다)
              SizedBox(
                width: _skillColW,
                child: hasSkills
                    ? Column(
                        children: [
                          for (var i = 0; i < 6; i++)
                            _kvLine(
                              _skillTwoChar(member, i),
                              member.skills[i],
                              _DescPalette.food,
                            ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              _verticalDivider(),
              // 컬럼 3: 무기·방패·갑옷 + HP/MP/EXP 수치
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _equipLine(
                      PartyStatusIconKind.weapon,
                      weaponName,
                      active: true,
                    ),
                    const SizedBox(height: 2),
                    _equipLine(
                      PartyStatusIconKind.shield,
                      shieldName,
                      active: member.shield != null,
                    ),
                    const SizedBox(height: 2),
                    _equipLine(
                      PartyStatusIconKind.armour,
                      armourName,
                      active: member.armour != null,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFF18233B),
                      ),
                    ),
                    _ratioLine(
                      'HP',
                      member.hp,
                      member.maxHp,
                      labelColor: _DescPalette.food,
                      valueColor: _DescPalette.coords,
                    ),
                    if (member.hasMagicPool) ...[
                      const SizedBox(height: 2),
                      _ratioLine(
                        'MP',
                        member.mp,
                        member.maxMp,
                        labelColor: _DescPalette.arrows,
                        valueColor: _DescPalette.arrows,
                      ),
                    ],
                    const SizedBox(height: 2),
                    _expLine(member.exp),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(String name, String role) {
    return Container(
      height: 19,
      padding: const EdgeInsets.only(bottom: 2),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: _DescPalette.divider, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      softWrap: false,
                      style: _body16.copyWith(color: _DescPalette.location),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$role(${_genderShort(member.gender)})',
                      maxLines: 1,
                      softWrap: false,
                      style: _body16.copyWith(color: const Color(0xFF8E9DB8)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'Lv.${member.level}',
            maxLines: 1,
            softWrap: false,
            style: _body16.copyWith(color: _DescPalette.gold),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 3),
    child: SizedBox(
      width: 1,
      height: double.infinity,
      child: ColoredBox(color: Color(0xFF18233B)),
    ),
  );

  Widget _kvLine(String label, int value, Color valueColor) {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: _body16.copyWith(color: const Color(0xFF7C8CA8)),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '$value',
                  maxLines: 1,
                  softWrap: false,
                  style: _body16.copyWith(color: valueColor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _equipLine(
    PartyStatusIconKind kind,
    String text, {
    required bool active,
  }) {
    return SizedBox(
      height: 18,
      child: Row(
        children: [
          PartyStatusIcon(kind: kind, size: 14, active: active),
          const SizedBox(width: 4),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  style: _body16.copyWith(
                    color: active
                        ? const Color(0xFFE6EFFC)
                        : _DescPalette.unlearned,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ratioLine(
    String label,
    int current,
    int max, {
    required Color labelColor,
    required Color valueColor,
  }) {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: _body16.copyWith(color: labelColor),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$current',
                        style: _body16.copyWith(color: valueColor),
                      ),
                      if (max > 0)
                        TextSpan(
                          text: '/$max',
                          style: _body16.copyWith(
                            color: const Color(0xFF6D7F9E),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _expLine(int exp) {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          Text(
            'EXP',
            maxLines: 1,
            softWrap: false,
            style: _body16.copyWith(color: const Color(0xFF7C8CA8)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '$exp',
                  maxLines: 1,
                  softWrap: false,
                  style: _body16.copyWith(color: const Color(0xFF9BB0CE)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InventoryView extends StatelessWidget {
  const _InventoryView({
    required this.world,
    required this.tab,
    required this.onSelectTab,
    required this.onDiscardEquipment,
  });

  final LoreWorld world;
  final HDInventoryTab tab;
  final ValueChanged<HDInventoryTab> onSelectTab;
  final VoidCallback onDiscardEquipment;

  static const TextStyle _itemStyle = TextStyle(
    fontFamily: 'DungGeunMo',
    fontSize: _bodyFontSize,
    height: 1.0,
  );

  static String _crystalShortName(String key) => switch (key) {
    CrystalKey.flame => '화염',
    CrystalKey.frost => '한파',
    CrystalKey.dark => '다크',
    CrystalKey.ebony => '에보니',
    CrystalKey.spirit => '영혼',
    CrystalKey.summon => '소환',
    CrystalKey.energy => '에너지',
    CrystalKey.chromatic => '크로매틱',
    CrystalKey.ball => '크리스탈 볼',
    _ => wt.itemName(key),
  };

  @override
  Widget build(BuildContext context) {
    final showCrystals = tab == HDInventoryTab.crystals;
    final entries = showCrystals
        ? [
            for (final c in crystalTable)
              (
                label: _crystalShortName(c.key),
                fullName: wt.itemName(c.key),
                count: world.countOf(c.key),
              ),
          ]
        : [
            for (final c in consumableTable)
              (
                label: wt.itemName(c.key),
                fullName: wt.itemName(c.key),
                count: world.countOf(c.key),
              ),
          ];

    final countColor = showCrystals
        ? _DescPalette.sectionHeader
        : _DescPalette.gold;

    return Column(
      key: const Key('inventory_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 22,
          padding: const EdgeInsets.only(bottom: 3),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: _DescPalette.divider, width: 1),
            ),
          ),
          child: Row(
            children: [
              _tab(
                tabKey: const Key('inv_tab_items'),
                label: '물품',
                selected: !showCrystals,
                onTap: () => onSelectTab(HDInventoryTab.items),
              ),
              const SizedBox(width: 6),
              _tab(
                tabKey: const Key('inv_tab_crystals'),
                label: '크리스탈',
                selected: showCrystals,
                onTap: () => onSelectTab(HDInventoryTab.crystals),
              ),
              const Spacer(),
              if (!showCrystals &&
                  world.backpack.values.any((count) => count > 0))
                TextButton(
                  onPressed: onDiscardEquipment,
                  style: TextButton.styleFrom(
                    foregroundColor: _DescPalette.labelText,
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontFamily: 'DungGeunMo',
                      fontSize: 12,
                      height: 1,
                    ),
                  ),
                  child: const Text('장비 버리기'),
                ),
              const Text(
                'I/F2',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'DungGeunMo',
                  fontSize: 11,
                  height: 1.0,
                  color: _DescPalette.mutedText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < 5; row++) ...[
          if (row > 0) const SizedBox(height: 1),
          SizedBox(
            height: 24,
            child: Row(
              children: [
                Expanded(
                  child: row < entries.length
                      ? _itemCell(entries[row], countColor: countColor)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: row + 5 < entries.length
                      ? _itemCell(entries[row + 5], countColor: countColor)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _tab({
    required Key tabKey,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: tabKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF13233E) : Colors.transparent,
            border: Border.all(
              color: selected ? const Color(0xFF2A436E) : Colors.transparent,
              width: 1,
            ),
            borderRadius: BorderRadius.circular(2),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: 'DungGeunMo',
              fontSize: 13,
              height: 1.0,
              color: selected
                  ? _DescPalette.sectionHeader
                  : _DescPalette.mutedText,
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemCell(
    ({String label, String fullName, int count}) entry, {
    required Color countColor,
  }) {
    final owned = entry.count > 0;
    return Tooltip(
      message: '${entry.fullName}: ${entry.count}개',
      waitDuration: const Duration(milliseconds: 350),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: owned ? _DescPalette.cellBg : const Color(0xFF090E1B),
          border: Border.all(
            color: owned ? _DescPalette.cellBorder : const Color(0xFF141D31),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(2),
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
                    entry.label,
                    maxLines: 1,
                    softWrap: false,
                    style: _itemStyle.copyWith(
                      color: owned
                          ? _DescPalette.coords
                          : _DescPalette.unlearned,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '${entry.count}',
              maxLines: 1,
              softWrap: false,
              style: _itemStyle.copyWith(
                color: owned ? countColor : const Color(0xFF33415C),
              ),
            ),
          ],
        ),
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
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
