# 작업 인계 문서 — 「공중 부상(Levitate)」 확정 반영 및 로어성 지하 샘플 맵 (`E1_LoreCellar`)

작성일: 2026-12-18  
기준 커밋: `e049959` (`feat(map): Lore2026용 OpenAPI/MCP 맵 에디터 추가`)  
상태: **1~5단계 완료. 로어성 서쪽 방의 (42,26) 계단에서 시험 가능.**

---

## 1. 작업을 이어받기 전에 반드시 읽을 규칙

1. **`AGENTS.md` (맵 편집 필수 규칙)**:
   - `lore2026_app/assets/maps/Map*.json` 및 `MapInfos.json`은 **절대 수동 편집하거나 별도 스크립트로 덮어쓰지 않는다.**
   - 맵 조회·생성·편집·검증은 반드시 `tools/mapEditor`의 **OpenAPI (`/api/ai/...`)** 또는 **MCP 서버 (`tools/mapEditor/mcp/server.mjs`)**만 사용한다.
   - `tools/mapEditor/vite.config.ts:153` 기준 dev 서버 기본 포트는 **`5310`**이다(`pnpm --dir tools/mapEditor dev`, `AGENTS.md`에 적힌 `5173`과 다르므로 주의).
   - 개구부(창살·카운터·창문)는 Dart 하드코딩(`wall_openings.dart`는 `e049959`에서 제거됨) 대신 표준 아틀라스 **`A5#344~#349`**(또는 `L5 region 10`)만 사용한다.
   - 맵 수정 후 반드시 `GET /api/ai/maps/<맵>/validate`로 오류 0건을 확인한다.
2. **`lore2026_app/HANDOFF.md` (공통 원칙)**:
   - 답변은 한국어로 한다.
   - 새 하위 에이전트(sub agent)를 만들지 않는다.
   - `git commit`은 사용자가 명시적으로 요청할 때만 수행한다.
   - 원작 동작을 언급할 때는 원작 Pascal 소스(`lore2026_app/reference/pascal_utf8/`)를 열고 파일명과 줄 번호를 함께 제시한다.

---

## 2. 확정된 기획 결정 사항 (`공중 부상`)

상세 정본은 `lore2026_app/docs/levitate_design.md`에 반영되어 있다.

- **작동 원리 — 「낙차 반응 부양 (추락 방지장)」**:
  - `공중 부상`(변화 30, MP 5)은 평소에 떠다니는 비행이 아니라, **평지에서는 평소처럼 땅을 딛고 걷다가 발밑이 꺼진 깊은 낙차에 들어설 때만 추락하는 힘을 되받아 몸을 띄우는 추락 방지장**이다.
- **지형·장치별 규칙**:
  - **절벽·낭떠러지·계곡·추락 구덩이**: 통과 (추락 방지).
  - **물 (`water`)**: 낙차가 없는 침수 지형이므로 진입 불가 (`물위를 걸음` 필요). `공중 부상`이 켜진 채(`waterWalk == 0`) 물 타일로 이동하려 하면 진행 기록 창에 아래 문구를 칸당 1회 출력한다:
    > `"공중 부상은 추락을 막을 뿐, 낙차가 없는 수면 위는 걸을 수 없습니다."`
  - **늪 (`swamp`) · 용암 (`lava`)**: **피해/중독 경감 없음** (원작 그대로 유지. 1부 `이블 갓`의 늪 속 레버도 `늪위를 걸음`이 꺼져 있으면 정상 작동).
  - **압력 발판·바닥 함정**: 평지 보행으로 체중이 그대로 실리므로 바닥 벽돌, 폭발 부비트랩(`MYSTSPEC.PAS:906-937`), 용암 함정(`MYSTSPEC.PAS:1494-1522`), 미끄럼 바닥이 원작대로 작동한다. 반대로 바닥이 무너져 떨어지는 추락형 구덩이에서는 추락을 막는다.
  - **`비행 부츠`**: 가격(금화 1,000) · 2부 피라미드 보상(3개·5개) · 3종 효과 동시 부여 모두 현행 유지.
- **좌하단 효과 아이콘 툴팁**:
  - 활성: `공중 부상 (적용 중) — 절벽·낭떠러지 추락 방지 (수면 불가)`
  - 비활성: `공중 부상 (꺼짐) — 절벽·낭떠러지 추락 방지`

---

## 3. 현재까지 완료된 변경 파일 (1~3단계)

### 3.1 문서 및 공중 부상 인게임 안내 (완료)
- `lore2026_app/docs/levitate_design.md` — 확정안 및 임시 샘플 맵 명세 반영
- `lore2026_app/HANDOFF.md` — 공중 부상 기획 항목 완료 표시(`[x]`)
- `packages/lore_world/lib/src/contract/outcome.dart` — `RefusalReason.waterBlockedWhileLevitating` 추가
- `packages/lore_world/lib/src/rules/field.dart` — `Terrain.water` 거절 시 `buffs.canLevitate` 분기 추가
- `packages/lore_world_text/lib/src/sentences.dart` — `waterBlockedWhileLevitating` 안내 문구 추가
- `lore2026_app/lib/application/field_rules.dart` — `HDFieldRules.refuseWater()` 추가
- `lore2026_app/lib/presentation/panels/player_sprite.dart` — 물 타일 이동 차단 시 같은 칸당 1회 `refuseWater()` 호출
- `lore2026_app/lib/presentation/panels/input_panel.dart` — `buff_levitation` 툴팁 문구 갱신

### 3.2 50×50 지하 샘플 맵 `E1_LoreCellar` 및 퍼즐 대본 (완료 · 검증 통과)
- `lore2026_app/assets/maps/Map069.json` (`E1_LoreCellar`, 50×50 `town`, `tools/mapEditor` OpenAPI로 생성·편집)
- `lore2026_app/assets/maps/MapInfos.json` (`id: 69`, `E1_LoreCellar` 등록 — OpenAPI 자동 갱신)
- `lore2026_app/assets/maps/tiletable.json` (`E1_LoreCellar` 등록 + 맵 전용 타일 `19: {a5: 128, action: "event"}` 설정 — `Map::ChangeTile`로 배수 수로·무너진 석판을 검은 구덩이로 바꾸기 위함)
- `lore2026_app/assets/ep1/LoreCellar.cm2` — 5종 퍼즐 대본 완성

**이미 완료한 검증**:
- `GET /api/ai/maps/E1_LoreCellar/validate` → `{"ok": true, "issues": []}` (오류·경고 0건)
- `GET /api/ai/maps/E1_LoreCellar/preview.png` 시각 확인 완료
- `tools/lore_cm2_check` (`dart bin/check.dart --assets ../../lore2026_app/assets`) → `파일 73개 · 오류 0 · 경고 1` (`ep1` 오류·경고 0건)

---

## 4. `E1_LoreCellar` (50×50) 구조 및 주요 좌표 (CM2 1-based 기준)

> 주의: 맵 에디터 API는 0-based(`API = CM2 - 1`), CM2 대본은 1-based다.  
> Episode 1 50×50 맵의 이동 가능 범위(`isInsideWalkRange`)는 CM2 기준 `x = 5..46, y = 5..46`이며 모든 방이 이 범위 안에 배치되어 있다.

- **출입구 (전실 `21~29, 38~45`)**:
  - 도착점: `(25, 43)` (`FACE_UP`)
  - 올라가는 돌계단(`a5: 195`, `ENTER`): `(25, 44)` → `LoadScript("E1_CastleLore", 42, 27)`
  - 별관 관리인 NPC: `(23, 42)` / 입구 푯말: `(27, 42)` / 서남 비품실(`13~19, 39~44`): 식량 `(14,40)`, 마법 회복약 `(14,43)`
- **서쪽 날개 (봉인 `CELLAR_SEAL_W`)**:
  1. 수직갱실(`6~16, 31~36`): 열린 수직갱 `10~12, 31~36`(`tile 19`) → `공중 부상` 도하 → 평지 압력 발판 `(7,33)`으로 북문 `(8,30)` 개방 (`CELLAR_W_DOOR1`)
  2. 균열 석판실(`6~16, 22~29`): `7~15, 24~27` 중 안전 경로(`x=7, y=25..27` → `x=7..14, y=25` → `14,24`) 외에는 허술한 석판(`tile 0`, `초감각` 아지랑이 감지, 밟으면 `tile 19`로 붕괴하되 `공중 부상`이면 추락 방어)
  3. 평형추 승강실(`11~17, 14~20`) & 지맥 진정실(`6~9, 15~19`): 지맥 진정석 `(7,17)`로 `공중 부상` 해제(`Party::SetBuff(CHECKIF_LEVITATION, 0)`) → `공중 부상 OFF` 상태로 평형추 `(14,17)` 작동(`CELLAR_WEIGHT_DOWN`, 철창 `(14,12)` 개방) → 다시 `공중 부상 ON`으로 해자 `y=13` 도하 → 서쪽 봉인석 `(11,8)`
- **동쪽 날개 (봉인 `CELLAR_SEAL_E`)**:
  1. 배수 밸브실(`34~40, 31~35`) & 지하 저수조실(`34~45, 37~45`): 수로 `34~45, 40~41`이 물(`tile 24`)로 차 있어 `공중 부상` 수면 불가 안내 확인 → 배수 밸브 `(39,32)` 작동(`CELLAR_DRAINED`)으로 수로를 빈 구덩이(`tile 19`)로 전환 → `공중 부상`으로 도하해 레버 `(37,44)` 작동(`CELLAR_E_GATE`, 문 `(41,33)` 개방)
  2. 거울 밀실 3칸(`32~45, 15~22`) & 밀폐 설계 기준실(`32~45, 9~13`): 북쪽 벽 `y=14` 너머 기준실의 표식을 **`투시`**로 보면 가운데 제2밀실 `(38,16)`이 정답(`CELLAR_MIRROR_SOLVED`, 문 `(35,23)` 개방). 오답 `(33,16)`·`(43,16)`은 함정 구덩이(`공중 부상`으로 방어). 제3밀실 구석 `(45,14)`는 위장 벽돌(`a5: 84, region: MOVE`, **`초감각`** 아지랑이)로 기준실 안쪽의 고대 기록관 `(38,10)`과 비밀 상자 `(33,10)`에 진입 가능.
  3. 동쪽 서고(`32~37, 24~29`) → 위장 벽돌 `(38,26)`(`a5: 84, region: MOVE`, **`초감각`** 아지랑이) → 동쪽 봉인실(`39~43, 24~29`) 봉인석 `(41,26)` 및 금화 상자 `(42,29)`.
- **북쪽 날개 (봉인 `CELLAR_SEAL_N`)**:
  - 심연 회랑(`22~28, 9~17`): 남북 심연(`y=15..16`, `y=9..10`)은 `공중 부상` 필수. 중간 기둥 통로(`y=11..14`)의 하강 풍압 함정석(`tile 0`, **`초감각`** 아지랑이)을 밟으면 `공중 부상` 해제 + `(25,17)` 복귀. 안전 경로(`23,14` → `23..27,13` → `27,12..11`) 통과 후 북쪽 봉인석 `(25,6)` 작동 시 중앙 귀환 다리(`25, 9~16`) 생성.
- **중앙 왕실 금고 (`22~28, 24~32`)**:
  - 창살 개구부 `A5#344`가 `(23,33)`·`(27,33)`에 배치되어 복도에서 내부 확인 가능.
  - 세 봉인(`CELLAR_SEAL_W`, `CELLAR_SEAL_E`, `CELLAR_SEAL_N`) 해제 시 정문 `(25,33)` 개방. 보상: 비행 부츠 2켤레 `(23,26)`, 로드안 비망록 `(25,25)`, 황금 3,000 + 수정 구슬 3개 `(27,26)`.

---

## 5. 시험 진입과 검증 (4~5단계)

### 4단계: 로어성 계단 연결 및 시작 주인공 구성
1. **로어성(`E1_CastleLore`, `Map006.json`) 서쪽 방의 임시 지하 계단**
   - 게임 좌표 `(42,26)`, 맵 에디터 API 좌표 `(41,25)`. L0 A5#65의 기본 동작은 `ENTER`다.
   - `(42,27)`에서 북쪽으로 한 번 누르고 ‘예’를 고르면 별관 `(25,43)`에 도착한다. 별관 남쪽 계단 `(25,44)`으로 나오면 `(42,27)`로 돌아온다.
2. **주인공 시작 상태 구성 (마법사 + 잠재적 에스퍼, 공중 부상·초감각·투시 즉시 사용 가능)**:
   - 사용자 요구사항: *"주인공은 마법사이면서 잠재적 에스퍼인데 위의 마법과 초능력을 모두 쓸 수 있는 상태로 시작해야해."*
   - 권장 스펙: `Family.mage`, `ClassId.mage` (`메이지`, `caps[MageSkill.change] == 30`이므로 `level: 4`일 때 `HDDevJump._raise`의 `20 + level * 5 = 40` 규칙에 의해 **변화 마법은 정확히 `30`**으로 고정되어 `공중 부상`은 쓰고 `물위를 걸음`(40)은 미습득 상태를 유지하며, **`fieldEspSkill`은 `40`**이 되어 `초감각`(20)과 `투시`(30)를 모두 40걸음 지속으로 즉시 쓸 수 있다. HP/MP 680, 식량 50).
   - 진입 경로 구현 시 기존 테스트(`test/flow/title_to_castle_lore_test.dart`, `test/dev/dev_jump_test.dart`, `test/dev/dev_scenes_test.dart`)를 깨지 않도록 주의:
     - `assets/dev/ep1.json`에 지하 샘플 전용 장면 추가(예: `1-00`을 추가할 경우 `1-01`에 `"from": null`을 명시해 기존 `1-01..1-60` 상속 체인이 바뀌지 않게 할 것).
     - 제목 화면의 ‘로어성 지하 샘플 시작’ 또는 개발자 장면 `1-00`을 선택하면 계단 앞 `(42,27)`에서 시작한다.
     - (선택) 일반 `1-01`이나 새 게임으로 계단에 내려온 경우를 대비해 관리인 또는 계단 안내에서 능력 준비 여부를 확인·보정할지 검토.

### 5단계: 테스트·검사 및 동작 검증
1. **단위/위젯/흐름 테스트 추가 및 전체 실행**:
   - `packages/lore_world`: `Terrain.water`에서 `levitation > 0 && waterWalk == 0` → `RefusalReason.waterBlockedWhileLevitating`, `levitation == 0 && waterWalk == 0` → `RefusalReason.waterBlocked`, 늪·용암 피해가 `levitation`에 영향받지 않음 검증.
   - `packages/lore_world_text`: `waterBlockedWhileLevitating` 문구 검증.
   - `lore2026_app/test/flow/lore_cellar_test.dart`에서 로어성 `(42,26)` ⇄ 별관 `(25,44)` 왕복, 시작 주인공의 세 능력, 세 봉인과 금고, 본편 네 곳의 회귀를 검증한다.
2. **최종 명령 검증**:
   - `cd packages/lore_world && dart test`
   - `cd packages/lore_world_text && dart test`
   - `cd lore2026_app && flutter test`
   - `cd lore2026_app && flutter analyze --no-pub --no-fatal-infos`
   - `cd tools/lore_cm2_check && dart bin/check.dart --assets ../../lore2026_app/assets`
   - `GET /api/ai/maps/E1_CastleLore/validate` 및 `GET /api/ai/maps/E1_LoreCellar/validate` 오류 0건 확인.
