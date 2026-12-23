import 'dart:async';
import '../language_text.dart';

import 'package:flutter/material.dart';
import '../../domain/console/console_log.dart';
import '../../hd_game_main.dart';
import '../../hd_config.dart';
import '../../utils/hd_text_utils.dart';

const TextStyle _bodyStyle = TextStyle(
  fontFamily: 'DungGeunMo',
  fontFamilyFallback: HDConfig.scriptFonts,
  color: Colors.grey,
  fontSize: HDConfig.consoleFontSize,
  height: HDConfig.consoleLineHeight,
);

const Color _dialogBackgroundColor = Color(0xFF515151);
const Color _headerBackgroundColor = Color(0xFF515151);

/// Dialog area (top-right of the 800×480 layout).
///
/// Three logical sections:
///  - **Header** (top, 1 line): set via `setHeader(...)`. Hidden when
///    empty so the body floats up.
///  - **Body**: dialogue lines from `addLog(isDialogue: true)`. When a
///    script-driven menu is active, it renders at the bottom of the
///    body — fixed bottom y, growing upward.
///  - **Footer**: "계속하려면 누르십시오 ..." shown while waiting on a key.
///
/// Description text (`addLog(isDialogue: false)` / `Log(...)`) lives in
/// `HDDescriptionPanel` instead — this widget no longer renders the
/// progress base layer.
class HDDialogPanel extends StatelessWidget {
  const HDDialogPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: HDConfig.consoleWidth,
      height: HDConfig.consoleHeight,
      decoration: BoxDecoration(
        color: _dialogBackgroundColor,
        border: Border.all(color: Colors.grey.shade900, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListenableBuilder(
        listenable: HDGameMain(),
        builder: (context, _) {
          final main = HDGameMain();
          final header = main.dialogHeader;
          final menu = main.activeMenu;
          final showMenu = menu != null && main.isScriptRunning;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (header.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  color: _headerBackgroundColor,
                  child: Text.rich(
                    HDTextUtils.parseRichText(header, baseStyle: _bodyStyle),
                  ),
                ),
                const SizedBox(height: HDConfig.dialogSectionGap),
              ],
              Expanded(
                child: _BodyArea(
                  eventLogs: main.eventLogs,
                  relocalized: main.hasRelocalizedEvents,
                  characterDetails: main.characterDetails,
                  menu: showMenu ? menu : null,
                ),
              ),
              const SizedBox(height: HDConfig.dialogFooterGap),
              _Footer(
                waiting: main.isWaitingForKey,
                hasNextLine: main.hasNextLine,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Body section: dialogue text top-aligned, optional script-driven menu
/// bottom-anchored. Menu grows upward as items are added.
class _BodyArea extends StatelessWidget {
  final List<String> eventLogs;
  final bool relocalized;
  final HDCharacterDetails? characterDetails;
  final HDMenu? menu;

  const _BodyArea({
    required this.eventLogs,
    required this.relocalized,
    required this.characterDetails,
    required this.menu,
  });

  @override
  Widget build(BuildContext context) {
    final body = <Widget>[
      if (characterDetails case final details?)
        _CharacterDetailsView(details: details),
      for (final line in eventLogs)
        if (line.isEmpty)
          const SizedBox(
            height: HDConfig.consoleFontSize * HDConfig.consoleLineHeight,
          )
        else
          Text.rich(
            HDTextUtils.parseRichText(
              line,
              baseStyle: _bodyStyle,
              converted: true,
            ),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (relocalized)
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: body,
              ),
            ),
          )
        else
          ...body,
        if (menu != null)
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: _MenuBlock(key: ObjectKey(menu), menu: menu!),
            ),
          ),
      ],
    );
  }
}

class _CharacterDetailsView extends StatelessWidget {
  const _CharacterDetailsView({required this.details});

  final HDCharacterDetails details;

  static const _nameStyle = TextStyle(
    fontFamily: 'DungGeunMo',
    fontSize: HDConfig.consoleFontSize,
    height: HDConfig.consoleLineHeight,
    color: Color(0xFF55FFFF),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('console_character_details'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          children: [
            HDText(details.name, style: _nameStyle),
            HDText(
              details.role,
              style: _nameStyle.copyWith(color: const Color(0xFF8E9DB8)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: _statTable('능력치', details.abilities)),
            Expanded(
              flex: 3,
              child: details.skills.isEmpty
                  ? const SizedBox.shrink()
                  : _statTable('기술치', details.skills),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statTable(String title, Map<String, int> values) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HDText(
          title,
          style: _nameStyle.copyWith(color: const Color(0xFF36C8C8)),
          textAlign: TextAlign.left,
        ),
        const SizedBox(height: 4),
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: IntrinsicColumnWidth(),
            1: IntrinsicColumnWidth(),
          },
          children: [
            for (final entry in values.entries)
              TableRow(
                children: [
                  HDText(
                    entry.key,
                    style: _bodyStyle,
                    textAlign: TextAlign.left,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(
                      left: HDConfig.consoleFontSize,
                    ),
                    child: HDText(
                      '${entry.value}',
                      style: _bodyStyle,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _MenuBlock extends StatefulWidget {
  final HDMenu menu;
  const _MenuBlock({super.key, required this.menu});

  @override
  State<_MenuBlock> createState() => _MenuBlockState();
}

class _MenuBlockState extends State<_MenuBlock> {
  final _cursor = GlobalKey();
  int? _previousIndex;

  void _revealChoice() {
    final context = _cursor.currentContext;
    if (context == null) return;
    final position = Scrollable.of(context).position;
    if (position.maxScrollExtent == 0) return;
    final row = context.findRenderObject()!;
    if (widget.menu.selectedIndex == 1) position.jumpTo(0);
    position.ensureVisible(
      row,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    position.ensureVisible(
      row,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    if (_previousIndex != menu.selectedIndex) {
      _previousIndex = menu.selectedIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealChoice());
    }
    return SingleChildScrollView(
      primary: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < menu.items.length; i++)
            Text.rich(
              HDTextUtils.parseRichText(
                menu.items[i],
                baseStyle: _bodyStyle.copyWith(color: _colorFor(i)),
              ),
              key: i == menu.selectedIndex ? _cursor : null,
            ),
        ],
      ),
    );
  }

  Color _colorFor(int index) {
    final menu = widget.menu;
    if (index == 0) return Colors.red; // title row
    if (index == menu.selectedIndex) return Colors.white; // cursor
    if (index <= menu.enabledCount) return Colors.grey; // enabled
    return Colors.grey.shade900; // disabled
  }
}

class _Footer extends StatelessWidget {
  final bool waiting;
  final bool hasNextLine;
  const _Footer({required this.waiting, required this.hasNextLine});

  @override
  Widget build(BuildContext context) {
    if (!waiting) {
      // Reserve the same vertical slot so the body doesn't jump when the
      // footer toggles on. One line at body height.
      return const SizedBox(
        height: HDConfig.consoleFontSize * HDConfig.consoleLineHeight,
      );
    }
    final label = HDText(
      hasNextLine ? '▼▼▼' : '계속하려면 누르십시오 ...',
      semanticsLabel: hasNextLine ? '다음 줄 있음' : null,
      style: TextStyle(
        color: Colors.yellow.shade600,
        fontSize: HDConfig.consoleFontSize,
        height: HDConfig.consoleLineHeight,
      ),
    );
    return hasNextLine ? _BlinkingHint(child: label) : label;
  }
}

class _BlinkingHint extends StatefulWidget {
  const _BlinkingHint({required this.child});
  final Widget child;

  @override
  State<_BlinkingHint> createState() => _BlinkingHintState();
}

class _BlinkingHintState extends State<_BlinkingHint> {
  late final Timer _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      setState(() => _visible = !_visible);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: _visible ? 1 : 0,
    alwaysIncludeSemantics: true,
    child: widget.child,
  );
}
