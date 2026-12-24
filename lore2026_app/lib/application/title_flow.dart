import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' as wt;
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'creation_status_data.dart';
import 'dev/dev_jump.dart';
import 'dev/dev_mode.dart';
import 'field_rules.dart';
import 'game_reload_exception.dart';
import 'game_session.dart';
import 'language_settings.dart';
import 'language_menu.dart';
import 'ports/host_binding.dart';
import 'ports/ui_host.dart';
import 'save_manager.dart';
import 'scripting/script_engine_adapter.dart';
import 'tile_event_dispatcher.dart';
import 'world_text.dart';

/// 제목 화면 — 편 고르기 · 캐릭터 만들기 · 이어 하기 · 끝난 뒤 돌아오기.
///
/// 세 편이 한 앱에 들어 있다. 편마다 따로 새로 시작하고, 인물과 진행은
/// 편끼리 이어지지 않는다(원작과 같다). **규칙은 세 편이 같다** — 제3부의
/// 시스템이다(기획서 `1st/07` · `2nd/07`).
///
/// 첫 화면에서 편을 고르면 해당 편의 오프닝을 거쳐 캐릭터 생성을 시작한다.
class HDTitleFlow extends ChangeNotifier {
  static final HDTitleFlow _instance = HDTitleFlow._internal();
  factory HDTitleFlow() => _instance;
  HDTitleFlow._internal();

  UiHost get _ui => HDHosts().ui;
  HDGameSession get _session => HDGameSession();

  bool _running = false;

  static const String devJumpLabel = '시나리오 중간에서 시작';

  static const trilogyTitle = '또 다른 지식의 성전 3부작';
  static const continueLabel = '이전의 게임 계속하기';
  static const creditsLabel = '이 게임은...';
  static const newGameLabel = '새로운 게임 시작하기';
  static const devMenuLabel = '개발자 메뉴';
  static const cellarLabel = '로어성 지하 샘플 시작';

  String get title =>
      HDLanguageSettings().source('title.trilogy', trilogyTitle);
  String get newGameMenuLabel =>
      HDLanguageSettings().source('title.newGame', newGameLabel);

  static const List<String> episodeTitles = [
    '제1부 「또 다른 지식의 성전」',
    '제2부 「다크 메이지 실리안 카미너스」',
    '제3부 「비전 속으로」',
  ];

  /// 제목 화면을 돈다. 게임이 시작되면(맵으로 가는 길이 정해지면) 끝난다.
  Future<void> run() async {
    if (_running) return;
    _running = true;
    _ui.beginNarrative();
    // 맵을 옮기는 도중에는 「맵도 없고 갈 곳도 없는」 순간이 있다 — 그때
    // 메뉴를 다시 열면 안 된다. 그래서 이동을 한 번이라도 요청했으면 끝낸다.
    final requestsAtStart = HDScriptEngine().navigationRequests;
    var initial = 1;
    try {
      while (_session.map == null &&
          HDScriptEngine().pendingNavigation == null &&
          HDScriptEngine().navigationRequests == requestsAtStart) {
        _ui.clearLogs();
        final dev = HDDevMode().enabled;
        final language = HDLanguageSettings();
        final localizedItems = [
          language.capture(() => title),
          language.capture(() => newGameMenuLabel),
          language.capture(
            () => language.source('title.continue', continueLabel),
          ),
          language.capture(
            () => language.source('title.credits', creditsLabel),
          ),
          if (dev)
            language.capture(
              () => language.source('title.developer', devMenuLabel),
            ),
          language.capture(() => language.source('title.cellar', cellarLabel)),
          language.capture(() => language.menuLabel),
        ];
        final items = localizedItems.map(language.resolve).toList();
        final picked = await _ui.showMenu(
          items,
          initialChoice: initial.clamp(1, items.length - 1),
          localizedItems: localizedItems,
        );
        initial = picked > 0 ? picked : 1;
        switch (picked) {
          case 1:
            final episode = await _ui.showWindowMenu([
              newGameMenuLabel,
              ...episodeTitles,
            ], centered: true);
            if (episode > 0) await startEpisode(episode);
          case 2:
            await _continueGame();
          case 3:
            await _showCredits();
          case 4 when dev:
            final choice = await _ui.showWindowMenu([
              devMenuLabel,
              devJumpLabel,
            ], centered: true);
            if (choice == 1) await HDDevJump().pickAndJump(centered: true);
          case _ when picked == items.length - 1:
            await showLanguageMenu(_ui);
          case 4 || 5:
            final jump = HDDevJump();
            final book = await jump.book(1);
            if (book != null) await jump.jump(book, '1-00');
        }
      }
    } on GameReloadException {
      // 불러왔다 — 제목 화면을 접는다.
    } finally {
      _running = false;
      await _ui.endNarrative(autoFlush: false);
    }
  }

  Future<void> _continueGame() async {
    final labels = <String>[];
    final slots = <int>[];
    for (var i = 0; i < HDSaveManager.slotCount; i++) {
      final s = await HDSaveManager.summary(i);
      if (s == null) continue;
      slots.add(i);
      labels.add(
        LoreMessages.text(
          "lore2026_app.lib.application.title_flow.message.5700e7abfdc99b72",
          "제{arg0}부  {arg1} · {arg2} · {arg3}년 {arg4}월 {arg5}일",
          {
            'arg0': s.episode,
            'arg1': LoreMessages.literalName(s.name),
            'arg2': s.mapTitle,
            'arg3': s.year,
            'arg4': s.month,
            'arg5': s.day,
          },
        ),
      );
    }
    if (slots.isEmpty) {
      await _ui.addLog('저장된 데이타가 없습니다!');
      await _ui.waitForAnyKey();
      return;
    }
    final picked = await _ui.showWindowMenu([
      '불러 내고 싶은 게임을 선택하십시오.',
      ...labels,
    ], centered: true);
    if (picked <= 0) return;
    _ui.clearLogs();
    await _ui.addLog(
      LoreMessages.text(
        "lore2026_app.lib.application.title_flow.message.f1ef583b6d7e9fb2",
        "{arg0}\n저장했던 게임을 불러오는 중...",
        {'arg0': labels[picked - 1]},
      ),
    );
    if (await HDSaveManager.loadGame(slots[picked - 1])) {
      _session.sessionId++;
      _ui.clearLogs();
    } else {
      await _ui.addLog('저장된 데이타가 없습니다!');
      await _ui.waitForAnyKey();
    }
  }

  bool _showingCredits = false;
  bool get showingCredits => _showingCredits;

  CreationStatusData? _creationStatus;
  CreationStatusData? get creationStatus => _creationStatus;

  void _setCreationStatus(CreationStatusData? status) {
    if (identical(_creationStatus, status)) return;
    _creationStatus = status;
    notifyListeners();
  }

  @visibleForTesting
  void setCreationStatusForTest(CreationStatusData? status) =>
      _setCreationStatus(status);

  static const creditsLines = <String>[
    '@E시나리오 & 프로그래밍 & 그래픽@@',
    '    : 안 영기',
    '@E배경 음악 & 음향 효과@@',
    '    : 국내외의 실력 있는 편곡자님들',
    '             ( 이름은 잘 모름 )',
    '@E도움을 주신 분@@',
    '    : 안 영훈',
    '',
    '제1부 「또 다른 지식의 성전」 1993',
    '제2부 「다크 메이지 실리안 카미너스」 1994',
    '제3부 「비전 속으로」 1995',
    '    제작 기간 : 1995년 2월 1일 저녁부터 2월 12일 새벽까지',
  ];

  Future<void> _showCredits() async {
    _showingCredits = true;
    notifyListeners();
    try {
      _ui.clearLogs();
      await _ui.waitForAnyKey();
    } finally {
      _showingCredits = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────── 새로 시작하기

  /// [episode] 편을 새로 시작한다: 여는 글 → 캐릭터 만들기 → `FLAG_START`.
  Future<void> startEpisode(int episode) async {
    final ep = Episode.fromNumber(episode);
    final engine = HDScriptEngine();
    if (ep == null || !await engine.loadEpisode(episode)) {
      _ui.clearLogs();
      await _ui.addLog(
        LoreMessages.text(
          "lore2026_app.lib.application.title_flow.message.f17f64acdc6a9ec1",
          "{arg0}은 아직 준비 중입니다.",
          {'arg0': episodeTitles[(episode - 1).clamp(0, 2)]},
        ),
      );
      await _ui.waitForAnyKey();
      return;
    }

    // 주인공이 아직 없다 — 여는 글이 `{주인공}` 을 쓰지 않도록 빈 세계에서 돈다.
    _session.party.world = LoreWorld(episode: ep);
    _session.gameOption.reset();
    _ui.clearLogs();
    try {
      late List<String> lines;
      await HDTileEventDispatcher().runExclusive(() async {
        lines = await engine.readOpeningLines();
      });
      _session.setScreenMode(HDScreenMode.title);
      if (!await _ui.showEpisodeTitle(
        episode,
        lines,
        localizedLines: engine.localizedOpeningLines,
      ))
        return;
      _session.setScreenMode(HDScreenMode.characterCreation);
      final hero = await _createCharacter();
      if (hero == null) return;
      _setCreationStatus(null);
      final newWorld = LoreWorld.newGame(ep, hero);
      if (ep == Episode.ep1 && !await _pickInitialCompanionsEp1(newWorld))
        return;

      _session.sessionId++;
      _session.party.world = newWorld;
      _session.gameOption.reset();
      _session.timer = null;
      _session.party.notifyListeners();
      _ui.clearLogs();

      final requestsBefore = engine.navigationRequests;
      await HDTileEventDispatcher().runExclusive(
        () => engine.runEpisode(HDScriptMode.start),
      );
      if (engine.navigationRequests == requestsBefore) {
        // 스크립트가 어디로도 보내지 않았다 — 조용히 제목에 머무르면 멈춘
        // 것처럼 보이므로 알린다.
        await _ui.addLog('@C시작 지점이 정해지지 않았습니다 (episode.cm2 의 FLAG_START).@@');
        await _ui.waitForAnyKey();
      }
    } finally {
      _setCreationStatus(null);
      // 맵으로 들어가지 않고 취소/종료됐다면 제목 화면으로 복귀한다.
      if (_session.map == null && HDScriptEngine().pendingNavigation == null) {
        _session.setScreenMode(HDScreenMode.title);
      }
    }
  }

  /// 제1부 생성의 마지막 단계 (1st/04 §4.2): 「당신과 동행하게 될 4명의 용사를
  /// 아래에서 골라 주십시오.」 — 열 명 중 넷을 2~5번에 앉힌다. 고를 때마다
  /// 그 사람의 능력치를 보이고 확인을 받는다. 아무도 고르지 않은 채 Esc 면
  /// 그만둔다(false — 제목 화면으로), 고르던 중의 Esc 는 처음부터 다시 고른다.
  Future<bool> _pickInitialCompanionsEp1(LoreWorld world) async {
    while (true) {
      _setCreationStatus(null);
      _ui.clearLogs();
      await _ui.addLog('당신과 동행하게 될 4명의 용사를 아래에서 골라 주십시오.');
      final picked = <String>[];
      var restart = false;
      while (picked.length < 4) {
        final left = [
          for (final k in initialCompanionsEp1)
            if (!picked.contains(k)) k,
        ];
        final members = [for (final k in left) rosterEp1[k]!.build()];
        final choice = await _ui.showWindowMenu([
          LoreMessages.text(
            "lore2026_app.lib.application.title_flow.message.e711821788299203",
            "동행할 용사 ({arg0}/4)",
            {'arg0': picked.length + 1},
          ),
          for (final m in members)
            '${LoreMessages.argument(wt.memberName(m, episode: Episode.ep1))} — ${LoreMessages.argument(wt.className(m))}',
        ]);
        if (choice <= 0) {
          if (picked.isEmpty) {
            if (await _confirmAbortCreation()) return false;
            continue;
          }
          restart = true;
          break;
        }
        final m = members[choice - 1];
        _ui.clearLogs();
        _setCreationStatus(
          CreationStatusData(
            family: m.family,
            highlightCaption:
                '${LoreMessages.argument(wt.genderName(m.gender))} · ${LoreMessages.argument(wt.className(m))}',
            highlightTitle: wt.memberName(m, episode: Episode.ep1),
            highlightSubtitle: familyName(m.family),
            primaryStats: [
              for (final a in const [
                Ability.strength,
                Ability.mentality,
                Ability.concentration,
                Ability.endurance,
                Ability.resistance,
              ])
                CreationStatEntry(
                  label: wt.abilityName(a),
                  value: m.ability(a),
                  max: abilityCap,
                ),
            ],
            secondaryStats: [
              for (final a in const [
                Ability.agility,
                Ability.accuracy,
                Ability.luck,
              ])
                CreationStatEntry(
                  label: wt.abilityName(a),
                  value: m.ability(a),
                  max: abilityCap,
                ),
            ],
            meta: [
              CreationMetaEntry(label: '체력 지수', value: '${m.maxHp}'),
              CreationMetaEntry(label: '마법 지수', value: '${m.maxMp}'),
              CreationMetaEntry(label: '레벨', value: '${m.level}'),
            ],
          ),
        );
        final ok = await _ui.showWindowMenu(
          ['이 사람을 일행에 참석시킬까요?', '예', '아니오'],
          x: 200,
          y: 316,
        );
        _setCreationStatus(null);
        if (ok == 1) picked.add(left[choice - 1]);
        _ui.clearLogs();
        await _ui.addLog('당신과 동행하게 될 4명의 용사를 아래에서 골라 주십시오.');
      }
      if (restart) continue;
      for (final k in picked) {
        world.join(rosterEp1[k]!.build());
      }
      _setCreationStatus(null);
      _ui.clearLogs();
      return true;
    }
  }

  Future<bool> _confirmAbortCreation() async {
    final res = await _ui.showWindowMenu([
      '캐릭터 만들기를 그만두고 타이틀로 돌아가시겠습니까?',
      '아니오',
      '예',
    ], centered: true);
    return res == 2;
  }

  /// 이름을 입력하기 전에 생성 방법을 고른다. 그만두면 null.
  Future<Member?> _createCharacter() async {
    while (true) {
      _setCreationStatus(null);
      _ui.clearLogs();
      final mode = await _ui.showWindowMenu([
        '캐릭터 생성 방법을 고르십시오',
        '직접 만들기',
        '자동으로 만들기',
      ], centered: true);
      switch (mode) {
        case 1:
          return _createCharacterManually();
        case 2:
          final hero = await _createCharacterAutomatically();
          if (hero != null) return hero;
        default:
          return null;
      }
    }
  }

  Future<Member?> _createCharacterAutomatically() async {
    const names = [
      'Raen',
      'Teron',
      'Seran',
      'Luen',
      'Aren',
      'Miel',
      'Lien',
      'Seon',
    ];
    final rng = HDFieldRules().rng;
    String? previousName;
    while (true) {
      final availableNames = names
          .where((name) => name != previousName)
          .toList();
      final name = availableNames[rng.nextInt(availableNames.length)];
      previousName = name;
      final hero = await _buildCharacter(
        automaticCreationInput(rng, name: name),
      );
      if (hero == null) return null;
      _showCharacterSummary(hero);
      final choice = await _ui.showWindowMenu(
        ['자동으로 만든 캐릭터', '이 캐릭터로 진행', '다시 자동 생성', '생성 방법 다시 선택'],
        x: 200,
        y: 316,
      );
      if (choice == 1) return hero;
      if (choice != 2) return null;
    }
  }

  void _showCharacterSummary(Member hero) {
    _ui.clearLogs();
    _setCreationStatus(
      CreationStatusData(
        family: hero.family,
        highlightCaption:
            '${LoreMessages.argument(familyName(hero.family))} · ${LoreMessages.argument(className(hero))}',
        highlightTitle: LoreMessages.literalName(hero.name),
        highlightSubtitle: genderName(hero.gender),
        primaryStats: [
          for (final ability in Ability.values.take(5))
            CreationStatEntry(
              label: abilityName(ability),
              value: hero.ability(ability),
              max: abilityCap,
            ),
        ],
        secondaryStats: [
          for (final ability in Ability.values.skip(5))
            CreationStatEntry(
              label: abilityName(ability),
              value: hero.ability(ability),
              max: abilityCap,
            ),
        ],
        meta: [
          CreationMetaEntry(label: '체력 지수', value: '${hero.hp}'),
          CreationMetaEntry(label: '마법 지수', value: '${hero.mp}'),
          CreationMetaEntry(label: '레벨', value: '${hero.level}'),
        ],
      ),
    );
  }

  /// 주인공을 직접 만든다 (제7장 7.5).
  Future<Member?> _createCharacterManually() async {
    String name = '';
    Gender gender = Gender.male;
    final variants = pickQuestionVariants(HDFieldRules().rng);
    final answers = <int>[];
    var introShown = false;
    var questionIndex = 0;
    CreationPreview? preview;
    var agility = 0, accuracy = 0, luck = 0;
    List<int>? lastAllocation;
    (int, List<int>)? classChoice;

    void showAbilities(CreationPreview p, List<int> three) {
      _ui.clearLogs();
      const labels = ['체력', '정신력', '집중력', '인내력', '저항력'];
      const threeLabels = ['민첩성', '정확성', '행운'];
      _setCreationStatus(
        CreationStatusData(
          family: p.family,
          highlightCaption: '적성 계열',
          highlightTitle: familyName(p.family),
          primaryStats: [
            for (var i = 0; i < 5; i++)
              CreationStatEntry(
                label: labels[i],
                value: p.abilities[i],
                max: abilityCap,
              ),
          ],
          secondaryStats: [
            for (var i = 0; i < three.length; i++)
              CreationStatEntry(
                label: threeLabels[i],
                value: three[i],
                max: abilityCap,
              ),
          ],
          meta: [
            CreationMetaEntry(label: '체력 지수', value: '${p.hp}'),
            CreationMetaEntry(label: '마법 지수', value: '${p.mp}'),
            const CreationMetaEntry(label: '레벨', value: '1'),
          ],
        ),
      );
    }

    var step = 0;
    while (true) {
      switch (step) {
        case 0: // ① 이름
          _setCreationStatus(null);
          _ui.clearLogs();
          final typed = await _ui.askText(
            '당신의 이름 :',
            maxLength: maxNameWidth,
            initial: name,
          );
          if (typed == null) {
            if (await _confirmAbortCreation()) return null;
            continue;
          }
          final trimmed = typed.trim();
          if (trimmed.isEmpty) continue;
          if (nameWidth(trimmed) > maxNameWidth) {
            await _ui.showMessageWindow('이름은 한글 4자 또는 영문 8자까지입니다.');
            continue;
          }
          name = trimmed;
          step = 1;

        case 1: // ② 성별
          _setCreationStatus(null);
          _ui.clearLogs();
          final g = await _ui.showWindowMenu([
            '당신의 성별은?',
            '남성',
            '여성',
          ], initialChoice: gender == Gender.female ? 2 : 1);
          if (g <= 0) {
            step = 0;
            continue;
          }
          gender = g == 1 ? Gender.male : Gender.female;
          step = 2;

        case 2: // ③ 성격 질문 열 개 — 질문마다 두 가지 판 중 하나가 나온다.
          _setCreationStatus(null);
          if (!introShown) {
            _ui.clearLogs();
            await _ui.addLog(
              '지금부터는 묻는 말에 대답을 해 주십시오. 그리고, 자신에게 맞는 답을 소신 있게 눌러 주십시오.',
            );
            await _ui.waitForAnyKey();
            introShown = true;
          }
          var backToGender = false;
          while (questionIndex < questionCount) {
            _ui.clearLogs();
            await _ui.addLog(
              LoreMessages.text(
                "lore2026_app.lib.application.title_flow.message.8919f536bb617187",
                "@E질문 {arg0} / {arg1}@@",
                {'arg0': questionIndex + 1, 'arg1': questionCount},
              ),
            );
            await _ui.addLog(
              questionText(questionIndex, variants[questionIndex]),
            );
            final picked = await _ui.showWindowMenu(
              [
                '당신의 선택은?',
                ...questionChoices(questionIndex, variants[questionIndex]),
              ],
              x: 200,
              y: 240,
            );
            if (picked <= 0) {
              if (questionIndex > 0) {
                questionIndex--;
                answers.removeLast();
                continue;
              }
              backToGender = true;
              break;
            }
            answers.add(picked);
            questionIndex++;
          }
          if (backToGender) {
            step = 1;
            continue;
          }
          preview = previewCreation(answers: answers, gender: gender);
          if (preview == null) return null;
          step = 3;

        case 3: // ④ 민첩성 · 정확성 · 행운에 40점
          final p = preview!;
          showAbilities(p, const []);
          final picked = await _ui.allocatePoints(
            title: '능력치 분배',
            labels: const ['민첩성', '정확성', '행운'],
            totalPoints: freePoints,
            cap: abilityCap,
            initialValues: lastAllocation,
            x: 40,
            y: 252,
          );
          if (picked == null) {
            questionIndex = questionCount - 1;
            if (answers.isNotEmpty) answers.removeLast();
            step = 2;
            continue;
          }
          agility = picked[0];
          accuracy = picked[1];
          luck = picked[2];
          lastAllocation = picked;
          showAbilities(p, [agility, accuracy, luck]);
          final ok = await _ui.showWindowMenu(
            ['이대로 하겠습니까?', '그렇습니다', '다시 나눈다'],
            x: 200,
            y: 316,
          );
          if (ok == 1) {
            step = 4;
          }
        // ESC(0) 또는 '다시 나눈다'(2) → 능력치 분배로 되돌아간다.

        case 4: // ⑤ 계급과 기술치
          final picked = await _pickClassAndSkills(preview!.family);
          if (picked == null) {
            step = 3;
            continue;
          }
          classChoice = picked;
          step = 5;

        case 5: // ⑥ 확인
          final choice = classChoice!;
          final hero = await _buildCharacter(
            CreationInput(
              name: name,
              gender: gender,
              answers: answers,
              agility: agility,
              accuracy: accuracy,
              luck: luck,
              skills: choice.$2,
              classId: choice.$1,
            ),
          );
          if (hero == null) return null;
          _showCharacterSummary(hero);
          final sure = await _ui.showWindowMenu(
            ['당신이 만든 캐릭터에 만족합니까?', '그렇습니다', '아닙니다'],
            x: 200,
            y: 316,
          );
          if (sure == 1) {
            return hero;
          }
          if (sure > 1 && await _confirmAbortCreation()) return null;
          step = 4;
      }
    }
  }

  Future<Member?> _buildCharacter(CreationInput input) async {
    final result = createCharacter(input);
    if (!result.ok) {
      debugPrint('[title] character creation refused: ${result.refusal}');
      await _ui.showMessageWindow('캐릭터를 만들지 못했습니다. 처음부터 다시 해 주십시오.');
      return null;
    }
    return result.member;
  }

  /// 계급을 고르고 기술치 60점을 나눈다. (계급 번호, 기술치 여섯).
  ///
  /// 원작은 여섯 기술치가 10 에서 시작하고 서로 점수를 옮기다 보면 조건이
  /// 맞는 계급이 밝아졌다. 여기서는 **계급을 먼저 고르고** 그 계급의 조건을
  /// 채운 뒤 남는 점수를 나눈다 — 닿는 결과는 같고 헛짚는 일이 없다.
  Future<(int, List<int>)?> _pickClassAndSkills(Family family) async {
    final classes = [
      for (final c in selectableClasses(family))
        if (c.requirements.fold<int>(0, (a, b) => a + b) <= skillPoints) c,
    ];
    while (true) {
      _ui.clearLogs();
      _setCreationStatus(
        CreationStatusData(
          family: family,
          highlightCaption: '적성 계열',
          highlightTitle: familyName(family),
          highlightSubtitle: '계급을 고르십시오',
          compactBanner: true,
        ),
      );
      final picked = await _ui.showWindowMenu(
        ['계급을 고르십시오', for (final c in classes) classNameOf(family, c.id)],
        x: 200,
        y: 140,
      );
      if (picked <= 0) return null;
      final clazz = classes[picked - 1];
      final skills = List<int>.of(clazz.requirements);
      final left = skillPoints - skills.fold<int>(0, (a, b) => a + b);

      if (left > 0) {
        final trainable = [
          for (var i = 0; i < 6; i++)
            if (clazz.caps[i] > 0) i,
        ];
        final fixedPoints = [
          for (var i = 0; i < 6; i++)
            if (clazz.caps[i] <= 0) skills[i],
        ].fold<int>(0, (a, b) => a + b);
        _ui.clearLogs();
        _setCreationStatus(
          CreationStatusData(
            family: family,
            highlightCaption: familyName(family),
            highlightTitle: classNameOf(family, clazz.id),
            highlightSubtitle: '기술 점수 분배',
            compactBanner: true,
          ),
        );
        final allocated = await _ui.allocatePoints(
          title: '기술 점수 분배',
          labels: [for (final i in trainable) skillNameOf(family, clazz.id, i)],
          totalPoints: skillPoints - fixedPoints,
          caps: [for (final i in trainable) clazz.caps[i]],
          minValues: [for (final i in trainable) clazz.requirements[i]],
          initialValues: [for (final i in trainable) skills[i]],
          x: 40,
          y: 120,
        );
        if (allocated == null) continue;
        for (var k = 0; k < trainable.length; k++) {
          skills[trainable[k]] = allocated[k];
        }
      }
      return (clazz.id, skills);
    }
  }

  // ──────────────────────────────────────────────── 끝난 뒤

  static const String _endingsKey = 'lore2026_endings';

  /// 본 엔딩을 적고 종료 화면을 낸 뒤 제목으로 돌아간다. 엔딩의 글은
  /// 스크립트가 이미 냈다.
  Future<void> finishWithEnding(String which) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getStringList(_endingsKey) ?? <String>[];
      final tag = 'ep${_session.episode}:$which';
      if (!seen.contains(tag)) {
        await prefs.setStringList(_endingsKey, [...seen, tag]);
      }
    } catch (e) {
      debugPrint('[title] could not record the ending: $e');
    }

    await _ui.fade(out: true);
    _ui.clearLogs();
    await _ui.fade(out: false, milliseconds: 200);
    await _ui.addLog('');
    final language = HDLanguageSettings();
    await _ui.addLog(
      language.selected.isScriptMode
          ? language.source('ending.complete.script', '            @F<< 끝 >>@@')
          : language.source('ending.complete', '            @F<< The End >>@@'),
    );
    await _ui.addLog('');
    await _ui.addLog(
      language.selected.isScriptMode
          ? language.source('ending.genius.script', '@E당신은 분명 천재입니다 !!!@@')
          : language.source('ending.genius', '@EYou must be a genius !!!@@'),
    );
    await _ui.waitForAnyKey();
    await returnToTitle();
  }

  /// 게임을 접고 제목 화면으로. [farewell] 이면 원작의 작별 인사를 낸다.
  Future<void> returnToTitle({bool farewell = false}) async {
    if (farewell) {
      _ui.clearLogs();
      final language = HDLanguageSettings();
      await _ui.addLog(
        language.selected.isScriptMode
            ? language.source(
                'ending.farewell.script',
                '@E모험의 상상력을 느껴 보십시오 !!@@',
              )
            : language.source(
                'ending.farewell',
                '@EFeel your RPG imagination !!@@',
              ),
      );
      await _ui.waitForAnyKey();
    }
    HDAudio().stopMusic();
    _session.resetToTitle();
    _ui.clearLogs();
    // 지금 도는 흐름(스크립트 · 메뉴)이 다 접힌 뒤에 제목 화면을 연다.
    unawaited(Future<void>.delayed(Duration.zero, run));
  }
}
