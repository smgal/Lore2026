# 인계 문서 — lore2026_app

2026-11-30 기준. 작업 트리, 검증 결과, 다음에 열 장면을 기록한다.

## 드라코니안 문자 (2026-12-19)

[드라코니안 문자와 재생성](DRACONIAN.md)에 연결형 자음과 모음 가획, 코드표를 기록했다. 개발 메뉴의 글·말 예문과 CM2 변환기를 연결했다. 본편 대사는 유지했다. 로컬 시안은 species_scripts_local/draconian/index.html에서 확인한다.

## 트롤 문자 (2026-12-19)

[트롤 문자와 본편 적용](TROLL.md)에 RTL 조판과 재현 절차를 기록했다. 게임과 로컬 변환기 모두 곡선형 Lore Troll Curve를 쓴다. 트롤 마을과 베스퍼성의 발화 15곳, 비문 1곳과 개발 메뉴의 글·말 예문에 적용했다. 재생성은 로컬 troll 폴더에서 `python vector.py`로 한다. 16px Flutter 출력과 콘솔 줄 폭, 주민의 습득 전후 대사를 테스트했다. 도안과 시안은 로컬 전용 species_scripts_local/troll에 있다.

## 코볼트 문자 (2026-12-19)

[제작 규칙과 본편 적용](KOBOLD.md)에 코드표, 합자와 자폭, 재생성 방법을 기록했다. 3부 코볼트성 용암 푯말 두 문구와 수비대·왕의 발화 여덟 곳이 글·말 습득에 따라 바뀐다. 원작 퀴즈와 전투 조건은 유지했다. 글꼴 원본과 미리보기는 로컬 전용 species_scripts_local/kobold에 있다.

## 전투 후속 검토 (2026-12-06)

- [ ] **도적 전용 클래스**. 현재 로어에는 도적의 은신·잠입 체계가 없다. 별도 클래스에 은신 상태로 한 걸음 다가간 뒤 다음 턴에 기습하는 능력을 배정할지 검토한다. 기존 암살자와의 역할 차이도 함께 살펴본다.
- [ ] **의식불명인 적을 공격하는 규칙**. 마지막 적이 쓰러졌을 때의 승리 조건, 마무리 시 일행 전체가 받는 경험치, 자동 표적 선택을 함께 본다. 적 하나를 살려 두고 나머지를 마무리하는 편이 유리한지 실제 전투에서 확인한다.
- [ ] **개체 배율과 무작위 조우 난도**. 기존 적 레벨과 보상식을 기준으로, 별도의 배율을 HP·SP에 적용하는 안을 검토한다. 필드별 범위와 일행 레벨 보정, 고정전의 대본 지정값은 밸런스 검증에서 정한다.
- [ ] **오크킹의 참전 타이밍**. 현재 오크킹은 거리 2에서 시작해 근접 행동을 선택하면 접근한다. 앞의 호위가 쓰러질 때까지 기다리는 연출을 검토한다.

- [ ] **적 SP와 전투 난도**. 초자연 능력 전용 적의 회복량, 순수 시전자가 소진 후 고비용 주문을 위해 SP를 모을지, 거리 2의 시전자가 여럿인 적 선공 전투의 초반 피해량을 함께 검증한다.

개발자 모드 **3-13 오크킹 앞**에서 북쪽으로 한 걸음 가면 거리 배치를 확인할 수 있다. 전투 시작 시 전사 둘과 아키몽크는 거리 1, 매직유저 둘과 오크킹은 거리 2다. 적 선공이 끝나면 접근한 적의 거리가 달라질 수 있다. 오크매직유저의 SP 소진·재시전과 방패 밀쳐내기는 이 장면에서, 도주·항복·자비 정산은 필드 무작위 조우에서 확인한다. [전투 규격](../packages/lore_battle/CONTRACT.md)

## 필드·마법 기획 검토 (2026-12-16)

- [x] **[탐험 초능력 설계 확정](docs/esper_field_design.md)**. [#1](https://github.com/smgal/Lore2026/issues/1)의 직업 공통 잠재력, 경험치 수련, 정신력별 비용, 에스퍼 전직 제한, 반신반인 특성 분리와 염동력 조작을 정했다. [#2 예언 안내 수정](https://github.com/smgal/Lore2026/pull/8)은 병합됐다.
- [ ] **다음은 [#3 초감각](https://github.com/smgal/Lore2026/issues/3)**. 구현 전 [지속 걸음과 저장 규칙](docs/esper_field_design.md#남은-결정)을 정한다. 주인공은 숙련도 0에서 무료 예언을 쓰고, 초감각은 20부터 쓴다. 3-49에서 숙련도 19와 20을 비교한다. 벽 가림과 투시는 #4에서 함께 구현한다. 반신반인 특성 분리는 별도 작업이며 전투 초능력은 탐험 개편 후에 논의한다.

- [x] **[공중 부상(Levitate)과 지형 통과 규칙 확정](docs/levitate_design.md)**. 평지에서는 평소처럼 걷고 깊은 낙차에서만 작동하는 추락 방지장으로 정의했다. 늪·용암 피해 경감은 두지 않고 바닥 발판·함정과 `비행 부츠`도 현행을 유지하며, `공중 부상` 중 물 진입 시 안내 문구를 출력한다. 검증용 임시 샘플 맵 `E1_LoreCellar`(로어성 서쪽 `42,26` 계단)를 추가했다.

## 콘솔 감수 (2026-12-18)

- [키 대기와 이동 재개 규격](CM2_GUIDE.md#pressanykey와-이동-재개-규격)을 기준으로 검토한다. 일반 결과는 `Result`, 진행 기록에도 남길 보상은 `Notice`를 쓴다. 사건 끝에 관례적으로 `PressAnyKey()`를 붙이지 않는다.
- [ ] 1-52에서 푯말을 한 번 확인하고 좌표가 남은 채로 레버까지 이동한다. 레버 작동 결과로 글이 교체되고 즉시 이동할 수 있는지 본다. 장소 안내 푯말도 현재 같은 방식으로 유지한다.
- [ ] 가이아 테라 성주의 물의 열쇠 지급 장면에서 대화가 끝난 뒤 경험치와 열쇠만 남는지 확인한다. 휴식·장비 변경·상점 구매 후에는 결과가 남고 메뉴 취소로 지워지지 않아야 한다.
- [ ] 무작위 전투 후 정산, 고정 전투 뒤 이어지는 대사, 즉시 맵을 옮기는 장면을 따로 확인한다. 전환 직전 읽어야 할 내용이 있으면 한 번만 기다린다.

## 재개 지점

1. 개발자 모드에서 **1부 → 7장 → `1-46 라바 게이트 앞`**을 연다. 이번에는 `(25,21)`에서 북쪽으로 두 번 눌러 임페리엄 마이너 입장 물음이 뜨는 것까지 확인했다. 다음에는 **예**를 골라 경비 전투, 로드안 대화, `E1_Imperium (25,6)` 도착까지 확인한다.
2. 이어서 **1부 → 8장 → `1-52 푯말과 레버`**를 연다. `(29,43)`의 푯말이 레버 위치를 알려 주는 것까지 확인했다. 다음에는 푯말을 읽고 `(25,27)` 레버를 밟아 성문이 나타나는지 확인한다.
3. 전투 기술 메뉴의 색상 표기 제거는 Chrome에서 확인했다. 검은 배경에서 일부 기술 개수와 MP 비용이 어둡게 보였으므로, 메뉴를 다시 손볼 때 글자 대비도 확인한다.

로컬 서버가 살아 있으면 [개발자 모드](http://127.0.0.1:5320/Lore2026/?dev=1)를 다시 연다. 세션이 종료됐으면 아래 작업 환경으로 새 브라우저를 띄운다. 현재 브라우저 탭은 `1-54` 전투 기술 메뉴 재검증 위치에 있다. 검증 캡처는 `%TEMP%\lore2026-browser-check`에 있다.

## 지금 상태

- **무엇:** 로어 3부작(1993 「또 다른 지식의 성전」 · 1994 「다크 메이지 실리안 카미너스」 · 1995 「비전 속으로」) 복각. Flutter 앱이고, 사건은 `assets/ep1` · `ep2` · `ep3` 의 cm2 대본에 있다.
- **정본은 원작 Pascal 소스다.** https://github.com/smgal/LoreTrilogy_1993
  - 기획서·공략집·기억과 다르면 소스를 따른다. 사용자가 확인한 원칙이다.
  - 파일은 **조합형** 한글이다. `iconv -f cp949` 는 깨지고 Python `bytes.decode('johab')` 로 읽힌다.
  - UTF-8 참조본은 [reference/pascal_utf8](reference/pascal_utf8/README.md), 원본 저장소는 `C:/_GIT_2026/LoreTrilogy_1993` 에 있다. 변환 예외와 기준 커밋은 참조본 안내를 본다.
  - 1부 `LORE_1993_src`, 2부 `DARK_1994_src`, 3부 `MYST_1995_src`.
- **설계 자료:** `~/_GIT/SMG_GameDesignVault/LORE_TRILOGY` — `GameDesign`(기획서, 편마다 부록 A) · `Walkthrough`(공략집).
- **Git:** 로컬 `main`과 `origin/main`의 기준 커밋은 `a1d3f85`다. 아래 새 변경은 로컬 작업 트리에 있다. 공개 Pages의 최신 배포도 `a1d3f85`에서 성공했다. [GitHub Pages](https://smgal.github.io/Lore2026/)
- **확인한 결과 (2026-11-30):**
  - 앱 테스트 75개와 Dart 패키지 5개의 테스트가 모두 통과했다.
  - 앱 정적 분석은 정보 메시지 35건과 함께 종료 코드 0으로 통과했다.
  - CM2 검사기에서 대본 72개, 오류 0건, 경고 2건(`COMPANIONS_MET`, `JOINED_POLLUX`)을 확인했다. 잘못된 명령을 넣은 임시 대본은 종료 코드 1로 실패했다.
  - Pages 경로를 사용하는 로컬 웹 릴리스 빌드와 `actionlint` 검사가 통과했다.

## 이번 작업

- 개발자 모드에서 1~3부 165개 장면을 메뉴로 골라 실제 맵으로 이동했다. 시작 맵과 좌표, 플래그, 변수 값을 확인한다. `1-57`과 `2-39`는 입장 연출 전후 좌표를 보고, `3-53`은 엔딩 B 저장과 제목 복귀까지 확인한다. [장면 검증](test/dev/dev_scenes_test.dart)
- 동료 이름이 개인 상태와 사람 선택 메뉴에서 비던 문제를 수정했다. 메뉴, 시설, CM2 대사에서 현재 편의 이름 표를 사용한다. Chrome에서 동료 목록과 베텔규스 개인 상태 화면을 확인했다. [이름 조회](lib/application/world_text.dart) · [회귀 테스트](test/flow/title_to_castle_lore_test.dart)
- 전투 기술 메뉴에서 `@F`, `@8`, `@@`가 그대로 보이던 문제를 수정했다. 선택 창은 색을 표시하고 화면에 보이는 글자로 너비를 잰다. 최신 Chrome 빌드에서 기술 그룹과 개별 기술 목록을 확인했다. [선택 창](lib/presentation/panels/window_view.dart) · [회귀 테스트](test/presentation/panels/selection_box_test.dart)
- 기존 CM2 검사기를 CI의 `cm2_script` 작업에 연결했다. 스크립트 오류가 발생하면 해당 작업이 실패하고 Pages 게시 조건을 통과하지 못한다. [CI 설정](../.github/workflows/ci.yml)

### 1부 Chrome 플레이 확인

| 장면 | 확인한 동작 |
| --- | --- |
| `1-01` | 로드안의 첫 대화 |
| `1-10` | 라스트디치 성주의 메이저 미라 의뢰 |
| `1-18` | 가이아 테라 성주의 황금의 봉인 의뢰 |
| `1-25` | 경험치 40,000과 물의 열쇠 지급 |
| `1-33` | 히드라 처치 보고와 경험치 150,000 지급 |
| `1-37` | 경험치 300,000과 늪의 열쇠 지급 |
| `1-46` | 임페리엄 마이너 입장 물음 |
| `1-52` | 푯말이 레버 위치 `(25,27)`를 안내 |
| `1-54` | 판저 바이퍼 전투 승리, 로드안과 에인션트 이블 연출, 반신반인 승격 |

`1-54`에서는 베텔규스의 화염 지대로 승리했다. 장면의 베텔규스는 대마법사이며, 현재 계급 규칙에서 사용할 수 있는 무기 계통이 없어 일반 공격이 맨손으로 표시된다. 머린은 이 전투에서 의식불명이 됐다. [계급 규칙](../packages/lore_world/lib/src/data/class_table.dart)

## 최근에 끝낸 일

### 1부 연출 2개 (원작 소스 순서대로)
- 판저 바이퍼를 이긴 뒤의 반신반인 장면 (`ep1/DungeonEvil.cm2`, LORESPEC.PAS:2045~2065)
  - 지도 칸에 「로드안」「에인션트 이블」 이름만 띄운다. 새 동사 `Battle::ShowEnemyNames` · `Battle::HideEnemyNames`.
- 엔딩 「이 게임의 끝마무리에 공헌한 인물」 (`ep1/Chamber.cm2`, LOREEND.PAS:127~212)
  - 줄마다 1부 인물 그림을 붙인다(`Letter::AddPicture`, 방식 `LETTER_CREDITS`). 원작과 다른 곳 하나: 배경이 바닥 무늬가 아니라 검은 바탕이다.
- 이로써 cm2 대본에 남은 TODO 표시는 0건이다.

### 개발자 모드 — 시나리오 중간에서 시작하기
- 사용법과 장면 자료 쓰는 법은 [README.md](README.md) 에 있다.
- 장면 165개: 1부 60 · 2부 45 · 3부 60(충성 · 반역 · 795년 갈래 포함). 자료는 `assets/dev/ep1.json` ~ `ep3.json`.
- 켜는 법:
  - 제목 화면 맨 아래 「[개발] 개발자 모드 켜기」. 고른 값은 다음 실행에도 기억한다.
  - 웹 주소에 `?dev=1`, 또는 데스크톱 실행 옵션 `--dart-define=LORE_DEV=true`.
- 코드: `lib/application/dev/` (`dev_mode.dart` 스위치 · `dev_scenes.dart` 자료 해석 · `dev_jump.dart` 건너뛰기와 메뉴)
- 일행을 맞추는 규칙:
  - 기술치는 「20 + 레벨 × 5」다.
  - 레벨 8 이상이면 마법사 계열 동료를 대마법사로 올린다.
  - 장비는 레벨에 맞는 값(500 × 레벨² + 500) 안에서 가장 비싼 것을 고른다.
  - 횃불은 기본 5(최대치)이다.
- 테스트 `test/dev/` 21개에서 장면 자료, 실제 입장 상태, 지정 목표 칸까지의 도달 가능성을 확인한다.

### 버그 수정 (2026-11-18)
| 증상 | 고친 곳 | 시험 |
|---|---|---|
| 전투 중 아래 상태 창 생명력이 안 바뀜 | `presentation/panels/status_panel.dart` — 전투 중에는 `HDCm2BattleAdapter().active` 의 값을 보인다 | 웹에서 확인 |
| 머리글이 있는 긴 글(1부 오프닝)의 마지막 줄이 「계속하려면 누르십시오」를 덮음 | `presentation/host/flutter_ui_host.dart` `linesPerPage` — 머리글이 없으면 13줄, 한 줄 머리글이면 10줄 | `test/presentation/host/dialog_page_test.dart` |
| 주인공 만들기 6번 질문의 긴 선택지가 잘림 | `presentation/panels/window_view.dart` `selectionBox` — 가장 긴 줄에 맞춰 창을 넓히고 화면 안으로 옮긴다 | `test/presentation/panels/selection_box_test.dart` |
| 맵에서 짧게 누른 키(걷기 · 말 걸기)가 무시됨 | `presentation/input/input_dispatcher.dart` 가 키가 내려간 순간을 `virtual_input_state.dart` 에 적고, `panels/player_sprite.dart` 가 다음 화면에서 한 번 쓴다 | 웹에서 확인 |
| 상태 칸에 「의식 불명」이 「의식 늘」로 잘림 | `status_panel.dart` — 칸보다 긴 글은 줄여서 보인다 | 웹에서 확인 |

- 「안 영기」 띄어쓰기는 **고치지 않았다.** 원작 1부 오프닝이 「제작자  안 영기  드림」으로 쓴다(LOREHELP.PAS:27). 3부 원작은 「안영기」와 「안 영기」를 둘 다 쓰고, 대본은 줄마다 원작대로다.

## 다음 할 일 (사용자와 정한 순서)

1. **개발자 모드로 장면을 직접 돌려 보기.** 위 재개 지점의 1부 두 장면을 이어서 확인한 뒤 2부와 3부의 대표 장면을 웹에서 점검한다. 이전 점검에서 3부 `3-47` 반역 직후 장면을 실행했다.
2. **기획 결정이 필요한 항목 (부록 A).** 사용자가 「나중에 전체적으로 보자」고 미뤘다. 2번을 하다 막히는 항목부터 사용자에게 묻는다.
   - 1부 21건 · 2부 15건 · 3부 20건, 모두 56건 (`GameDesign/1st|2nd/11_부록A_원작동작과_버그.md`, 3부는 `GameDesign/15_부록A_원작동작과_버그.md`).
   - 이미 정한 것:
     - 3부 트롤킹 협상 금액은 금화 20,000 이다.
     - 1부 수용소 병사가 다시 덤비는 것은 원작대로 둔다.
     - 3부 하데스 테라로 가는 동굴(HdsGate) 출구는 원작대로 없다. 반역 루트가 아닐 때 입구를 막을지는 아직 정하지 않았다.
   - 게임을 끝낼 수 없게 되는 것이 먼저다. 3부 예:
     - 빛의 성에 걸어서 들어갈 수 없다.
     - 이동 구슬만 가지고 신전 섬에 건너가면 돌아올 수 없다.
     - 코볼트킹 탈출 전투에서 주인공이 혼자면 도망칠 수 없다.
3. **최종 배포 전에** `lib/application/dev/dev_mode.dart` 의 `HDDevMode.switchOnTitle` 을 `false` 로 바꾼다. 제목 화면의 켜기 · 끄기 줄이 사라진다.

## 작업 환경

### 시험 · 검사
```bash
cd lore2026_app
flutter test                    # 앱 테스트 75개
flutter test test/dev/          # 개발자 모드 장면 165개
flutter analyze --no-pub --no-fatal-infos

cd ../tools/lore_cm2_check
dart pub get
dart run bin/check.dart --assets ../../lore2026_app/assets   # 파일 72 · 오류 0 · 경고 2
```

### 웹 빌드와 서버

Windows에서 로컬 서버가 종료됐으면 `lore2026_app` 폴더에서 다음 명령으로 다시 연다. 브라우저 주소는 `http://127.0.0.1:5320/?dev=1`이다.

```powershell
flutter run -d web-server --release --web-hostname=127.0.0.1 --web-port=5320
```

Pages와 같은 경로를 점검할 때는 `flutter build web --release --base-href /Lore2026/`으로 빌드하고 `build/web`을 `/Lore2026/` 아래에 제공한다. 기본 경로의 빌드 결과를 직접 제공하려면 다음 명령을 쓴다.

```bash
cd lore2026_app
flutter build web --release
cd build/web && python3 -m http.server 5320 --bind 127.0.0.1   # http://127.0.0.1:5320/?dev=1
```

### 브라우저로 확인하기
- 웨일 카나리아는 원격 디버깅이 꺼져 있다. 사용자의 브라우저를 다시 띄우지 않고 **따로 헤드리스 크롬**을 쓴다.
  ```bash
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
    --remote-debugging-port=9333 --user-data-dir=<임시 폴더>/chrome_prof \
    --window-size=1600,960 http://127.0.0.1:5320/
  ```
- Windows에서는 별도 프로필로 Chrome을 띄운다. 로컬 서버를 새로 열었으면 `$url`에 그 주소를 넣는다.
  ```powershell
  $profile = Join-Path ([IO.Path]::GetTempPath()) ('lore-chrome-' + [Guid]::NewGuid())
  $url = 'http://127.0.0.1:5320/?dev=1'
  Start-Process -FilePath 'C:/Program Files/Google/Chrome/Application/chrome.exe' -WindowStyle Hidden -ArgumentList @('--headless', '--remote-debugging-port=9333', "--user-data-dir=$profile", '--window-size=1360,900', $url)
  ```
- 조종은 [tool/cdp.mjs](tool/cdp.mjs)로 한다. Windows에서는 Node 22의 내장 WebSocket으로 실행했다.
  ```bash
  node tool/cdp.mjs nav "http://127.0.0.1:5320/?dev=1" 7000 -- key ArrowDown 3 -- key Enter -- sleep 800 -- shot /tmp/a.png
  ```
- **다시 빌드한 뒤에는 캐시를 무시하고 다시 읽는다.** 그냥 열면 브라우저가 예전 `main.dart.js` 를 쓴다.
  ```bash
  node tool/cdp.mjs cdp Network.enable -- cdp Network.setCacheDisabled '{"cacheDisabled":true}' -- cdp Page.reload '{"ignoreCache":true}' -- sleep 7000
  ```
- 개발자 모드에서 1-54 로 가는 키 순서 (제목 화면에서): `ArrowDown 3` → `Enter` → `Enter`(1부) → `ArrowDown 8` → `Enter`(9장) → `ArrowDown 1` → `Enter`.

### 셸
- `grep` 은 셸 함수로 감싸여 있어 결과가 없을 때 아무것도 찍지 않는다. `/usr/bin/grep` 을 쓴다.

## 알아 둘 규칙과 함정

- **좌표:** 대본 좌표는 1부터, 엔진 안(`pendingNavigation`)은 0부터다.
- **맵 상태:** 다른 맵의 칸 변화는 저장하지 않는다. 맵에 들어올 때 `FLAG_MAP` 이 플래그를 보고 다시 칠한다. 그래서 한 시점은 「플래그 + 변수 + 일행 + 자리 + 시각」으로 다시 만들 수 있다. 개발자 모드가 이 성질을 쓴다.
- **개발자 모드 장면의 한계:**
  - 진행 플래그만 넣었고, 보물 상자 플래그는 넣지 않았다. 가진 돈은 어림값이다.
  - 장면마다 켠 플래그 조합은 대본을 읽고 정했다. 원작으로 확인한 것이 아니다.
  - `ending: true` 장면은 입장 순간의 상태를 기록한 뒤 엔딩과 제목 화면 복귀를 확인한다.
  - 반역 루트의 예약 사건은 1분 뒤로 줄여 두었다 (`timer [1, 1]` 등).
- **대화 창 한 쪽:** 줄 수는 `HDFlutterUiHost.linesPerPage` 가 패널 배치로 셈한다. 패널(`console_panel.dart`)의 여백 · 간격을 바꾸면 이 셈도 맞춘다.
- **선택 창 너비:** 그 자리의 기본 글씨(`DefaultTextStyle`)로 잰다. 테마가 글자 사이를 띄워서, 글꼴과 크기만으로 재면 짧게 나온다.
- **cm2 에 동사를 더하면** `assets/common/cm2_symbols.json` 도 고친다. 검사기와 앱이 이 표 하나를 읽는다. 안내는 [CM2_GUIDE.md](CM2_GUIDE.md).

## 사용자가 정해 둔 것

- 답은 한국어로 한다.
- 새 하위 에이전트(sub agent)를 만들지 않는다.
- 커밋은 요청이 있을 때만 한다.
- GitHub 이슈와 PR을 만들 때는 항상 `smgal`을 담당자로 지정한다.
- 원작 동작을 말할 때는 원작 소스를 열고 줄 번호와 함께 말한다. 찾지 못했으면 「찾지 못했다」고 쓰고, 「없다」고 쓰지 않는다.
- 3부 하데스 테라 입구 같은 부록 A 항목은 「나중에 전체적으로」 보기로 했다.
