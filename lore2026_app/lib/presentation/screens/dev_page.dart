import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:flutter/material.dart';
import '../language_text.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' as wt;

import '../../application/dev/dev_jump.dart';
import '../../application/dev/dev_mode.dart';
import '../../application/dev/dev_scenes.dart';
import '../../application/dev/dev_tools.dart';
import '../../application/dev/progress_descriptions.dart';
import '../../application/game_session.dart';
import '../../application/language_settings.dart';
import '../../application/tile_event_dispatcher.dart';
import '../../domain/lighting/sight_calculator.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';

typedef _Destination = (DevSceneBook, String);

class DevPage extends StatefulWidget {
  const DevPage({super.key});
  static final navigatorKey = GlobalKey<NavigatorState>();
  static Route<_Destination>? _route;
  static bool get isOpen => _route != null;

  static void close() {
    if (_route?.isCurrent == true) navigatorKey.currentState!.pop();
  }

  static Future<void> open() async {
    final nav = navigatorKey.currentState;
    if (nav == null || isOpen || !HDDevMode().enabled) return;
    await HDTileEventDispatcher().runExclusive(() async {
      final route = PageRouteBuilder<_Destination>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const DevPage(),
      );
      _route = route;
      try {
        final destination = await nav.push(route);
        await route.completed;
        if (destination != null) {
          await HDDevJump().jump(destination.$1, destination.$2);
        }
      } finally {
        _route = null;
        HDGameMain().refresh();
      }
    });
  }

  @override
  State<DevPage> createState() => _DevPageState();
}

class _DevPageState extends State<DevPage> {
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final session = HDGameSession();
  LoreWorld get world => session.party.world;
  final dev = HDDevMode();
  late int episode = session.episode;
  late final currentBook = HDDevJump().book(session.episode);
  late Future<DevSceneBook?> book = currentBook;
  DevScene? selected;
  String? chapter;
  final keySearch = TextEditingController();
  final knownFlags = <String>{};
  final knownVars = <String>{};
  int? seat;
  int level = 10;
  bool variables = false;
  bool activeOnly = false;

  @override
  void initState() {
    super.initState();
    HDLanguageSettings().addListener(_languageChanged);
    knownFlags.addAll(session.gameOption.flags.keys);
    knownVars.addAll(session.gameOption.variables.keys);
    currentBook.then((b) {
      if (!mounted || b == null) return;
      setState(() {
        for (final sc in b.scenes) {
          for (final flag in (sc.raw['flags'] as List? ?? []).cast<String>()) {
            knownFlags.add(flag.replaceFirst(RegExp('^-'), ''));
          }
          knownVars.addAll((sc.raw['vars'] as Map? ?? {}).keys.cast<String>());
        }
      });
    });
  }

  void _languageChanged() => setState(() {});

  @override
  void dispose() {
    HDLanguageSettings().removeListener(_languageChanged);
    keySearch.dispose();
    super.dispose();
  }

  void change(VoidCallback action) {
    setState(action);
    session.party.notifyListeners();
    HDGameMain().refresh();
  }

  static const gap = SizedBox(height: 10);
  static const pad = EdgeInsets.all(14);

  Widget toggle(String label, bool value, VoidCallback action) => FilterChip(
    label: HDText(label),
    selected: value,
    onSelected: (_) => change(action),
  );

  Widget group(String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      HDText(title, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
      gap,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = session.party;
    final c = world.calendar;
    final time =
        '${c.year}.${c.month}.${c.day}  ${c.hour.toString().padLeft(2, '0')}:${c.minute.toString().padLeft(2, '0')}';
    return Theme(
      data: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff47dfc6),
          brightness: Brightness.dark,
        ),
        visualDensity: VisualDensity.compact,
        fontFamilyFallback: HDConfig.scriptFonts,
        inputDecorationTheme: const InputDecorationTheme(
          isDense: true,
          border: OutlineInputBorder(),
        ),
      ),
      child: DefaultTabController(
        length: 5,
        child: ScaffoldMessenger(
          key: messenger,
          child: Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.build_outlined, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: HDText(
                            LoreMessages.text(
                              "lore2026_app.lib.presentation.screens.dev_page.message.892e1fafef7cf743",
                              "제{arg0}부  {arg1}  ({arg2}, {arg3})\n{arg4}",
                              {
                                'arg0': session.episode,
                                'arg1':
                                    session.mapInfo?.name ??
                                    session.gameOption.mapName,
                                'arg2': p.x + 1,
                                'arg3': p.y + 1,
                                'arg4': time,
                              },
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        toggle(
                          '무작위 조우 끄기',
                          dev.noEncounters,
                          () => dev.noEncounters = !dev.noEncounters,
                        ),
                        const SizedBox(width: 10),
                        TextButton.icon(
                          onPressed: DevPage.close,
                          icon: const Icon(Icons.close),
                          label: const HDText('닫기  Tab'),
                        ),
                      ],
                    ),
                  ),
                  const TabBar(
                    labelPadding: EdgeInsets.zero,
                    tabs: [
                      Tab(child: HDText('테스트 위치')),
                      Tab(child: HDText('일행 전체')),
                      Tab(child: HDText('개인 상태')),
                      Tab(child: HDText('진행')),
                      Tab(child: HDText('시간 · 시야')),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        scenes(),
                        party(),
                        member(),
                        progress(),
                        lighting(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String chapterLabel(String name) {
    final number = RegExp(r'^(\d+)장').firstMatch(name);
    if (number != null) return '$episode-${number[1]}';
    if (name.contains('결말')) return name.split('—').last.trim();
    return name == '지하 별관 샘플' ? '지하 별관' : name;
  }

  Widget scenes() => Padding(
    padding: pad,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 3; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: HDText(
                    LoreMessages.text(
                      "lore2026_app.lib.presentation.screens.dev_page.message.0573ec28bf419e42",
                      "제{arg0}부",
                      {'arg0': i},
                    ),
                  ),
                  selected: episode == i,
                  onSelected: (_) => setState(() {
                    episode = i;
                    book = HDDevJump().book(i);
                    chapter = null;
                    selected = null;
                  }),
                ),
              ),
          ],
        ),
        Expanded(
          child: FutureBuilder<DevSceneBook?>(
            future: book,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final b = snapshot.data;
              if (b == null || b.scenes.isEmpty) {
                return const Center(child: HDText('장면 자료를 읽을 수 없습니다.'));
              }
              final chapters = b.chapters;
              final active =
                  chapter ??
                  chapters.firstWhere(
                    (name) => name.startsWith('1장'),
                    orElse: () => chapters.first,
                  );
              final list = b.inChapter(active);
              final target = selected;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final name in chapters)
                        ChoiceChip(
                          tooltip: displayText(name),
                          showCheckmark: false,
                          labelPadding: EdgeInsets.zero,
                          label: HDText(chapterLabel(name)),
                          selected: active == name,
                          onSelected: (_) => setState(() {
                            chapter = name;
                            selected = null;
                          }),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: HDText(
                      LoreMessages.text(
                        "lore2026_app.lib.presentation.screens.dev_page.message.0f141bc2ebb38384",
                        "{arg0}  ·  {arg1}개 장면",
                        {'arg0': active, 'arg1': list.length},
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ListView.builder(
                            key: ValueKey((episode, active)),
                            itemCount: list.length,
                            itemBuilder: (context, i) {
                              final s = list[i];
                              return ListTile(
                                dense: true,
                                minTileHeight: 34,
                                selected: s == target,
                                selectedTileColor: Theme.of(
                                  context,
                                ).colorScheme.secondaryContainer,
                                title: HDText(s.label),
                                onTap: () => setState(() => selected = s),
                              );
                            },
                          ),
                        ),
                        const VerticalDivider(width: 24),
                        Expanded(
                          flex: 2,
                          child: target == null
                              ? const Center(child: HDText('시험할 장면을 선택하세요.'))
                              : ListView(
                                  children: [
                                    HDText(
                                      target.label,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    gap,
                                    HDText(target.check ?? target.chapter),
                                    gap,
                                    const HDText(
                                      '저장하지 않은 진행을 버리고 이 장면에서 새로 시작합니다.',
                                    ),
                                    gap,
                                    FilledButton.icon(
                                      onPressed: () => Navigator.pop(context, (
                                        b,
                                        target.id,
                                      )),
                                      icon: const Icon(Icons.play_arrow),
                                      label: const HDText('장면 불러오기'),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  void train(List<Member> members, int target, {bool maxSkills = false}) {
    change(() {
      if (!maxSkills) level = target;
      for (final m in members) {
        HDDevJump.raiseLevel(m, target, maxSkills: maxSkills);
      }
    });
    feedback(
      maxSkills
          ? '기술치를 최대로 올리고 회복했습니다.'
          : LoreMessages.text(
              "lore2026_app.lib.presentation.screens.dev_page.message.5c97ae0e0d516b49",
              "레벨 {arg0} 미만인 일행의 레벨을 올리고 회복했습니다.",
              {'arg0': target},
            ),
    );
  }

  void feedback(String message) {
    messenger.currentState!
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: HDText(message),
          duration: const Duration(milliseconds: 1300),
        ),
      );
  }

  Widget training(List<Member> members) => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      FilledButton.tonal(
        onPressed: () {
          change(() => members.forEach(DevTools.recover));
          feedback(
            LoreMessages.text(
              "lore2026_app.lib.presentation.screens.dev_page.message.5e18b0b4cb95e183",
              "선택한 {arg0}명이 완전히 회복했습니다.",
              {'arg0': members.length},
            ),
          );
        },
        child: const HDText('완전 회복'),
      ),
      OutlinedButton(
        onPressed: () => train(members, 1, maxSkills: true),
        child: const HDText('기술치 최대'),
      ),
      _Number(
        '목표 레벨',
        level,
        1,
        maxLevel,
        (v) => train(members, v),
        actionLabel: '레벨 올리기',
      ),
    ],
  );

  Widget party() {
    final b = world.buffs;
    final o = session.gameOption;
    return ListView(
      padding: pad,
      children: [
        training(world.presentMembers.toList()),
        gap,
        group('환경 마법 · 초능력', [
          toggle(
            '공중 부상',
            b.canLevitate,
            () => b.levitation = b.canLevitate ? 0 : FieldBuffs.full,
          ),
          toggle(
            '수면 보행',
            b.canWalkOnWater,
            () => b.waterWalk = b.canWalkOnWater ? 0 : FieldBuffs.full,
          ),
          toggle(
            '늪 보행',
            b.canWalkOnSwamp,
            () => b.swampWalk = b.canWalkOnSwamp ? 0 : FieldBuffs.full,
          ),
          toggle(
            LoreMessages.text(
              "lore2026_app.lib.presentation.screens.dev_page.message.69f3d92995cffbe7",
              "독심 {arg0}",
              {'arg0': b.mindReadSteps},
            ),
            b.isMindReading,
            () => b.mindReadSteps = b.isMindReading
                ? 0
                : FieldBuffs.mindReadDuration,
          ),
          toggle(
            LoreMessages.text(
              "lore2026_app.lib.presentation.screens.dev_page.message.50a7a4f6a6459f7d",
              "초감각 {arg0}",
              {'arg0': b.extrasensorySteps},
            ),
            b.extrasensorySteps > 0,
            () => b.extrasensorySteps = b.extrasensorySteps > 0 ? 0 : 100,
          ),
          toggle(
            LoreMessages.text(
              "lore2026_app.lib.presentation.screens.dev_page.message.0da2461864ecd87a",
              "투시 {arg0}",
              {'arg0': b.clairvoyanceSteps},
            ),
            b.clairvoyanceSteps > 0,
            () => b.clairvoyanceSteps = b.clairvoyanceSteps > 0 ? 0 : 100,
          ),
        ]),
        group('수련 · 특수 마법', [
          toggle(
            '초능력 수련',
            world.espTrainingUnlocked,
            () => world.espTrainingUnlocked = !world.espTrainingUnlocked,
          ),
          toggle(
            '특수 마법',
            world.specialMagicUnlocked,
            () => world.specialMagicUnlocked = !world.specialMagicUnlocked,
          ),
        ]),
        const HDText('종족 언어 · 체크하면 습득'),
        for (var row = 0; row < 4; row++)
          Row(
            children: [
              for (final (label, key, sample)
                  in DevTools.languages.skip(row * 2).take(2))
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      value: o.flag(key),
                      selected: o.flag(key),
                      onChanged: (_) => change(() => DevTools.toggleFlag(key)),
                      title: Row(
                        children: [
                          HDText(label),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: HDText(
                                DevTools.sample(sample),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontFamilyFallback: HDConfig.scriptFonts,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget member() {
    final seats = world.presentSeats.toList();
    if (seats.isEmpty) return const Center(child: HDText('일행 없음'));
    final current = seat ?? seats.first;
    final m = world.seats[current]!;
    return ListView(
      key: ValueKey(current),
      padding: pad,
      children: [
        group('대상', [
          for (final i in seats)
            ChoiceChip(
              label: HDText(
                wt.memberDisplayName(world.seats[i]!, episode: world.episode),
              ),
              selected: i == current,
              onSelected: (_) => setState(() => seat = i),
            ),
        ]),
        training([m]),
        gap,
        group(
          LoreMessages.text(
            "lore2026_app.lib.presentation.screens.dev_page.message.b28eab4cb0ae20f5",
            "레벨 {arg0}  ·  HP {arg1}/{arg2}  ·  MP {arg3}/{arg4}",
            {
              'arg0': m.level,
              'arg1': m.hp,
              'arg2': m.maxHp,
              'arg3': m.mp,
              'arg4': m.maxMp,
            },
          ),
          [
            _Number('HP', m.hp, 1, m.maxHp, (v) => change(() => m.hp = v)),
            _Number('MP', m.mp, 0, m.maxMp, (v) => change(() => m.mp = v)),
            _Number('중독', m.poison, 0, 255, (v) => change(() => m.poison = v)),
            if (m.hasEspPotential)
              _Number(
                '탐험 초능력',
                m.fieldEspSkill,
                0,
                100,
                (v) => change(() => m.fieldEspSkill = v),
              ),
          ],
        ),
        const HDText('기술치 최대와 레벨 올리기는 회복도 함께 적용합니다. 현재보다 낮은 레벨로 내리지는 않습니다.'),
      ],
    );
  }

  Widget progress() => Builder(
    builder: (context) {
      final o = session.gameOption;
      knownFlags.addAll(o.flags.keys);
      final query = keySearch.text.trim();
      final known = variables ? knownVars : knownFlags;
      final names =
          known
              .where(
                (k) =>
                    k.toLowerCase().contains(query.toLowerCase()) &&
                    (!activeOnly ||
                        (variables ? o.variables.containsKey(k) : o.flag(k))),
              )
              .toList()
            ..sort();
      final add =
          query.isNotEmpty &&
          !known.contains(query) &&
          RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(query);
      return Padding(
        padding: pad,
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final v in [false, true])
                  ChoiceChip(
                    label: HDText(v ? '변수' : '플래그'),
                    selected: variables == v,
                    onSelected: (_) => setState(() {
                      variables = v;
                      keySearch.clear();
                    }),
                  ),
                toggle('현재 값만', activeOnly, () => activeOnly = !activeOnly),
                SizedBox(
                  width: 240,
                  child: TextField(
                    controller: keySearch,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: displayText('이름 검색 또는 직접 입력'),
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                if (add)
                  TextButton(
                    onPressed: () => change(() {
                      known.add(query);
                      activeOnly = false;
                      if (variables) {
                        o.variables[query] = 0;
                        o.refresh();
                      } else {
                        DevTools.toggleFlag(query);
                      }
                    }),
                    child: HDText(variables ? '변수 추가' : '플래그 켜기'),
                  ),
              ],
            ),
            gap,
            Expanded(
              child: names.isEmpty
                  ? const Center(child: HDText('검색 결과 없음'))
                  : ListView.builder(
                      key: ValueKey((variables, query, activeOnly)),
                      itemCount: names.length,
                      itemBuilder: (context, i) {
                        final k = names[i];
                        final description = HDText(
                          progressDescription(k, variable: variables),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        );
                        if (!variables) {
                          return CheckboxListTile(
                            dense: true,
                            title: HDText(k),
                            subtitle: description,
                            value: o.flag(k),
                            onChanged: (_) =>
                                change(() => DevTools.toggleFlag(k)),
                          );
                        }
                        return ListTile(
                          title: HDText(k),
                          subtitle: description,
                          trailing: _Number(
                            '',
                            o.variable(k),
                            -2147483648,
                            2147483647,
                            (v) => change(() {
                              o.variables[k] = v;
                              o.refresh();
                            }),
                            key: ValueKey(k),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    },
  );

  Widget lighting() {
    final c = world.calendar;
    final rt = session.mapRuntime;
    final type = session.gameOption.mapType;
    final sight = world.sight(
      HDSightCalculator.mapKindOf(type),
      darknessZone: rt.darkZone,
    );
    final moon = HDSightCalculator.moonlightIntensity(
      world: world,
      mapType: type,
      darkZone: rt.darkZone,
      mapAllowsMoonlight: session.mapInfo?.allowsMoonlight,
    );
    void preset(int hour, int minute, {int? day}) => change(() {
      rt.darkZone = false;
      if (day != null) {
        c.day = day;
        world.setTorch(0);
      }
      c
        ..hour = hour
        ..minute = minute
        ..second = 0;
    });
    return ListView(
      padding: pad,
      children: [
        group('게임 시각', [
          _Number('년', c.year, 1, 9999, (v) => change(() => c.year = v)),
          _Number('월', c.month, 1, 12, (v) => change(() => c.month = v)),
          _Number('일', c.day, 1, 30, (v) => change(() => c.day = v)),
          _Number('시', c.hour, 0, 23, (v) => change(() => c.hour = v)),
          _Number('분', c.minute, 0, 59, (v) => change(() => c.minute = v)),
        ]),
        group('시각 바로 설정', [
          for (final (label, h, m) in [
            ('새벽', 5, 59),
            ('정오', 12, 0),
            ('황혼', 18, 9),
            ('자정', 0, 0),
          ])
            OutlinedButton(onPressed: () => preset(h, m), child: HDText(label)),
          for (final (label, d) in [('그믐', 1), ('반달', 8), ('보름', 15)])
            OutlinedButton(
              onPressed: () => preset(22, 0, day: d),
              child: HDText(
                LoreMessages.text(
                  "lore2026_app.lib.presentation.screens.dev_page.message.beb979c348a92fa2",
                  "{arg0} 밤",
                  {'arg0': label},
                ),
              ),
            ),
        ]),
        group(
          LoreMessages.text(
            "lore2026_app.lib.presentation.screens.dev_page.message.212aaf4cfaaa09f4",
            "시야 반경 {arg0}  ·  달빛 {arg1}%  {arg2}",
            {
              'arg0': sight.radius ?? "전체",
              'arg1': (moon * 100).round(),
              'arg2': session.mapInfo?.allowsMoonlight == false
                  ? "(달빛 차단)"
                  : "",
            },
          ),
          [
            toggle('완전 암흑', rt.darkZone, () {
              rt.darkZone = !rt.darkZone;
              if (rt.darkZone) world.setTorch(0);
            }),
            const HDText('횃불'),
            for (var i = 0; i <= LoreWorld.torchLimit; i++)
              ChoiceChip(
                label: HDText(i == 0 ? '끄기' : '$i'),
                selected: world.torch == i,
                onSelected: (_) => change(() => world.setTorch(i)),
              ),
          ],
        ),
        const HDText('달 모양을 선택하면 해당 날짜 22시로 이동하고 횃불을 끕니다.'),
      ],
    );
  }
}

class _Number extends StatefulWidget {
  const _Number(
    this.label,
    this.value,
    this.min,
    this.max,
    this.apply, {
    this.actionLabel,
    super.key,
  });
  final String label;
  final String? actionLabel;
  final int value, min, max;
  final ValueChanged<int> apply;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  late final controller = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(_Number oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) controller.text = '${widget.value}';
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final n = int.tryParse(controller.text);
    if (n != null && n >= widget.min && n <= widget.max) {
      widget.apply(n);
    } else {
      controller.text = '${widget.value}';
    }
  }

  Widget step(int delta) => IconButton(
    tooltip: displayText('${widget.label} ${delta > 0 ? "증가" : "감소"}'),
    icon: Icon(delta > 0 ? Icons.add : Icons.remove, size: 16),
    onPressed: () {
      final value = int.tryParse(controller.text) ?? widget.value;
      if (widget.max < widget.min) return;
      final next = (value + delta).clamp(widget.min, widget.max);
      controller.text = '$next';
      if (widget.actionLabel == null) widget.apply(next);
    },
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.actionLabel != null
        ? 258
        : widget.label.isEmpty
        ? 234
        : 180,
    child: Row(
      children: [
        step(-1),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: widget.label.isEmpty
                  ? null
                  : displayText(widget.label),
              suffixIcon: widget.actionLabel != null
                  ? TextButton(
                      onPressed: submit,
                      child: HDText(widget.actionLabel!),
                    )
                  : IconButton(
                      tooltip: displayText(
                        LoreMessages.text(
                          "lore2026_app.lib.presentation.screens.dev_page.message.35cf767475b9e1be",
                          "적용 ({arg0} ~ {arg1})",
                          {'arg0': widget.min, 'arg1': widget.max},
                        ),
                      ),
                      onPressed: submit,
                      icon: const Icon(Icons.check, size: 18),
                    ),
            ),
          ),
        ),
        step(1),
      ],
    ),
  );
}
