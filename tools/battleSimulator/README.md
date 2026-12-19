# Lore2026 전투 시뮬레이터

[전투력 보정 검증 및 적용 v9](ASSESSMENT_V9.md)에서 실제 완주 승패 기반 등급을 채택했다. 1~5인·6~8인 적 편성을 새 시드로 재검증하고 `bin/assessment_policy.dart`, `bin/assessment_policy_summary.py`로 사전 도주·선공·자동 허용을 비교한다. 이전 버전 시트와 재현 정책은 유지한다.

[전력비 경계 통제 및 독립 재검증 v8](BOUNDARY_V8.md)에서 같은 편성의 HP·인원·적 수·선공을 비교하고 새 설정 5,635행으로 등급 경계를 확인했다. `python bin/boundary_v8_summary.py`와 `python bin/boundary_v8_holdout_summary.py`로 고정 결과를 검산한다.

[전력비와 완주 승패 경계 v7](BOUNDARY_V7.md)는 낮은 전력비의 집중 표본과 강제 선공 비교로 등급 경계를 추정한다. `python bin/boundary_summary.py`로 고정 결과를 집계한다.

[승패 재측정 v6](OUTCOME_V6.md)는 v5와 같은 전투를 HP 중단 없이 진행한다. 열세·우세는 최종 승패로 평가하며 HP 절반 이하는 보조 지표로만 기록한다. `dart run bin/outcome.dart summary sheets/outcome-results-v6.json.gz out/outcome.json`으로 집계한다.

[선공별 적용 검증 v5](OPENING_V5.md)는 적 선공에 v3, 통상·아군 선공에 v4를 적용해 부상 없는 승리와 부상 중단의 차이를 비교한다. `dart run bin/risk.dart v5 summary sheets/risk-results-v5.json.gz out/opening.json`으로 집계한다.

[승리 정산 순서 검증 v4](SETTLEMENT_V4.md)는 같은 라운드에 부상과 승리가 겹치는 경우를 분석한다. `dart run bin/risk.dart audit out/quick.json`으로 v3의 첫 라운드 승리 2,340건을 재생하고, `dart run bin/risk.dart v4 summary sheets/risk-results-v4.json.gz out/settlement.json`으로 새 표본의 결과를 집계한다.

[개인별 HP 여유와 첫 공격 검증 v3](RISK_V3.md)는 [사전 계획](RISK_V3_PLAN.md)에 따라 현행·전력 3배·첫 공격 예측을 비교한다. `bin/risk.dart`로 27개 장면의 결과를 집계하고, 한 명만 다친 조건을 포함한 전투를 재생할 수 있다.

[필드 독립 검증 v2](FIELD_V2.md)는 24개 개발자 장면의 실제 조우표로 현행 등급과 전투력 3배 후보를 비교한다. `bin/field.dart`로 시드별 결과를 집계하거나 전투 하나를 재생한다. 아래 v1 검증표와 웹 비교 화면은 기존 조건을 유지한다.

[3차 전투력 검증](POWER.md)에서 개인합·팀합 비교, 물리 저항 100 이상인 적의 예외 처리와 50라운드 수동 전환 제안을 확인한다. `dart run bin/power.dart out/assessment.json.gz`로 고정 기준표에서 가설별 통계를 다시 계산할 수 있다.

**2차 검증표**는 [검증 결과와 재실행 안내](VALIDATION.md)를 참고한다. 도구 폴더에서 `dart pub get` 후 `dart run bin/web.dart`를 실행하면 [로컬 비교 화면](http://127.0.0.1:5187/)에서 6,515개 조건과 시드별 기록을 볼 수 있다. 아래는 1차 단일 실험과 장면 내보내기 절차다.

저장소 루트에서 PowerShell로 실행한다. Flutter SDK에 포함된 Dart와 Git을 사용한다. 검증 환경은 Dart 3.14.0이다.

```powershell
Set-Location lore2026_app
flutter pub get
flutter test --no-pub tool/export_battle_test.dart
Set-Location ../tools/battleSimulator
dart pub get
dart run tool/generate.dart
dart run bin/sim.dart replay examples/orcs.json 5-5 1 out/replay.json
dart run bin/sim.dart batch examples/orcs.json out/orcs.json
dart run bin/sim.dart replay out/orcs.json 1-8 1 out/injury.json
dart analyze
dart test
Set-Location ../../lore2026_app
flutter test --no-pub tool/check_battle_replay_test.dart
```

앱의 [내보내기 도구](../../lore2026_app/tool/export_battle_test.dart)가 `assets/dev/ep3.json`을 DevSceneBook.resolve로 읽고 HDDevJump.buildWorld → LoreBridge.setupOf → BattleSetup.toJson을 거쳐 [3-10](examples/3-10.json)과 [3-12](examples/3-12.json)를 갱신한다. 적이 비어 있는 무작위 조우 입력이다. 맵 전환과 게임 저장은 수행하지 않는다. 제공된 입력을 그대로 쓰려면 도구 폴더에서 Dart 명령부터 실행한다.

## 결과 읽기

- `batch CONFIG OUTPUT`은 표준 출력과 `OUTPUT.md`에 비교표를 쓰고 OUTPUT에 JSON을 쓴다. 행 키는 정규 인원과 편성 이름을 하이픈으로 잇는다. 예를 들어 `1-8`은 [오크 실험](examples/orcs.json)의 주인공 혼자와 오크전사 8명이다.
- `replay CONFIG ID SEED OUTPUT`은 단일 전투를 실행한다. CONFIG 자리에 저장한 결과 JSON을 주면 내장된 장면과 설정을 사용한다. 엔진은 현재 체크아웃을 사용하므로 버전과 로컬 변경도 확인한다. 시드는 first부터 count개이며 단일 실행은 이 범위 밖도 가능하다.
- 결과에는 Git HEAD, 작업 트리 변경 여부, Dart 버전, 원본 설정과 장면, 기본값을 채운 정책이 들어간다. 집계는 각 행의 samples를 분모로 counts를 읽는다. nonWinSeeds에서 중단이나 오류가 난 시드를 찾는다. surrenders는 항복 제안 횟수로 승패와 중복될 수 있다.
- 단일 기록은 replay.setup, start, log, injury, final을 본다. log에는 라운드, 단계별 명령과 이벤트, 아군 HP가 있다. 라운드 경계에서 같은 엔진 호출로 발생한 다음 RoundStarted를 새 라운드로 분리한다. 중단하면 다음 라운드를 표시하지 않는다. 정산이 없으면 final.outcome은 null이다.
- 마지막 Flutter 검사는 위 명령의 5대5 시드 1 완주 기록을 사용한다. 앱의 자동 명령은 별도 콜백이 없어 각 명령을 앱의 리더 좌석과 대조하고 별도 Battle에 주입한다. 실제 HDBattleRunner가 advance할 때마다 양측 HP와 마지막 BattleOutcome을 대조한다.

## 설정

[혼성 완주](examples/mixed.json)와 [트롤사냥꾼 강제 자동](examples/trolls.json)도 같은 CLI로 실행한다.

```powershell
dart run bin/sim.dart batch examples/mixed.json out/mixed.json
dart run bin/sim.dart batch examples/trolls.json out/trolls.json
```

- scene은 설정 파일 기준 상대 경로다. setup.episode가 적 표를 결정한다. sizes는 점유한 정규 좌석을 순서대로 앞에서부터 선택하며 좌석 번호와 대열은 유지한다. 보조 좌석 5는 assistant가 true일 때만 별도 포함한다.
- formations의 각 이름에 적 그룹 배열을 넣는다. 그룹마다 key, count(기본 1), distance(1~3칸), [EnemyOverride](../../packages/lore_battle/lib/src/contract/battle_setup.dart)의 JSON 필드인 override를 쓴다. 한 명만 바꿀 때는 해당 개체를 별도 그룹으로 분리한다. 최대 8명이다.
- policy.opening 기본값 current는 앱의 시드 고정 조우처럼 사전 도주와 선공을 판정한다. 양측 평균 민첩성이 같으면 적이 먼저 행동한다. 압도 등급은 일행만 첫 턴을 얻는다. 사전 도주 실패 시 release가 true이면 보내 준다. normal, enemy, party는 사전 도주를 생략하고 각각 일반 개전, 적 단독, 아군 단독 첫 라운드를 강제한다.
- force 기본값 false는 현행 메뉴의 자동 선택 조건을 따른다. 열세에서 강제하려면 true로 지정한다. start.menuAuto는 강제 여부와 무관하게 게임의 등급·건강 조건을 표시한다. 앱처럼 변형 키의 조우 등급은 기본 표 조회와 명시한 덮어쓰기를 사용한다. 기본 표에서 찾지 못하면 해당 수치는 0으로 계산된다. 전투 자체는 엔진이 변형을 해석한다.
- mode 기본값 safety는 시작 시 건강 조건을 요구한다. 정규 대원이 행동 불가이거나 HP가 절반 이하가 된 첫 단계를 기억하고 라운드가 끝나면 멈춘다. 전투가 끝났으면 정산을 우선하고 항복 결정이 오면 즉시 멈춘다. finish는 같은 시드로 처음부터 다시 실행하며 전투 중 HP 중단을 무시한다. response를 kill, release, recruit 중 지정한다. 시작부터 부상한 일행을 시험하려면 finish와 force를 함께 쓴다. 완주 승률은 선택한 자동 정책의 결과다.
- win, lose, evade는 엔진 종료다. injury, surrender, retreated, released, unavailable은 각각 부상 중단, 항복 대기, 사전 도주, 보내 주기, 자동 선택 불가다. maxSteps(기본 20000), maxRounds(기본 500) 초과는 stepLimit, roundLimit으로 남긴다. 포섭 불가 등 미지원 결정은 unsupported, 실행 예외는 exception이다. 이 네 경우에는 결과 저장 후 종료 코드 1을 반환한다. 설정 및 파일 오류는 종료 코드 2다.

## 웹과 검증 확장

[실행기](lib/simulator.dart)는 파일이나 Flutter에 의존하지 않는다. 웹에서는 두 JSON을 experiments에 전달하고 각 Simulator의 run 또는 batch를 호출한다. 대량 실험은 trace를 끄고 특정 시드에만 켠다. [생성기](tool/generate.dart)는 앱의 조우 판정 함수와 엔진의 BattleEvent 필드에서 순수 Dart 바인딩을 생성한다. 조우식이나 이벤트가 바뀌면 다시 생성하고 테스트로 동기화를 확인한다. 조우 메뉴의 평균 계산이나 개전 순서가 바뀔 때는 Simulator 생성자와 run도 함께 대조한다.
