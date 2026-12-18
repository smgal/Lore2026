# Lore2026 맵 에디터 — AI API 가이드

이 문서는 AI 에이전트(MCP 도구, 경량/저비용 LLM, 스크립트)가 **Lore2026**(`lore2026_app/assets/maps/*.json`)의 맵을 실수 없이 생성·수정하기 위한 실전 명세다.
`GET /api/ai` 가 항상 이 문서를 반환한다. Base URL 은 에디터 dev 서버(기본 `http://localhost:5310`).

---

## ★ 가장 쉬운 3단계 편집 레시피 (저비용 AI 권장)

Lore2026 맵은 6개 레이어로 이루어져 있지만, **직접 6개 레이어를 따로 만질 필요가 없다.**
가상 레이어 **`layer: "tile"` (원작 타일 번호 `0~55`)** 하나만 쓰면 바닥(`L0`)·바닥 장식(`L1`)·오브젝트(`L2`,`L3`)·행동(`L5`) 5개 레이어가 게임 규격(`tiletable.json`)에 맞춰 **한 번에 원자적으로 읽기/쓰기** 된다.

1. **맵 요약 + 타일 팔레트 확인**: `GET /api/ai/maps/E1_CastleLore`
   - 파일명(`Map006.json`)과 논리 이름(`E1_CastleLore`) **둘 다 모든 API 경로에서 그대로 쓸 수 있다.**
   - 응답의 `tilePalette` 배열에서 이 맵이 쓰는 `tile` 번호(`0~55`), `action`(`MOVE`/`BLOCK`/`TALK`/`SIGN`/`ENTER`/`EVENT`/`WATER`/`SWAMP`/`LAVA`), `isDefault`(기본 바닥), `usedCount` 를 확인한다.
   - 멀티모달(비전) 모델이라면 `GET /api/ai/palette.png?kind=tile&file=E1_CastleLore` **한 장**으로 모든 타일의 생김새와 번호표를 한눈에 볼 수 있다.
2. **수정할 영역 읽기**: `GET /api/ai/maps/E1_CastleLore/region?layer=tile&x=10&y=10&w=10&h=10`
   - `0~55` 숫자로 된 2D 배열 `rows` 와 각 번호의 뜻(`legend`)이 돌아온다.
3. **배치 편집 + 검증**: `POST /api/ai/maps/E1_CastleLore/edit`
   ```json
   {"ops":[
     {"op":"rect", "layer":"tile", "x":10, "y":10, "w":5, "h":5, "tile":44},
     {"op":"set",  "layer":"tile", "x":12, "y":12, "tile":23},
     {"op":"set",  "layer":"tile", "x":12, "y":14, "tile":0}
   ]}
   ```
   - `tile: 0` 은 언제나 **「숨은 이벤트 칸」**(기본 바닥 그림 + 밟으면 CM2 `FLAG_EVENT` 발동)이다.
   - 기존 NPC/오브젝트를 지우고 기본 바닥으로 되돌릴 때는 `{"op":"clearCell", "x":12, "y":12}` (또는 기본 바닥 `tile` 번호)를 쓰면 잔여 오브젝트와 `region` 비트가 깨끗이 제거된다.
   - 편집 후 `GET /api/ai/maps/E1_CastleLore/validate` 와 `GET /api/ai/maps/E1_CastleLore/preview.png?x=8&y=8&w=12&h=12&tile=24&coords=1&grid=1` 로 결과를 확인한다.

---

## 좌표계 주의 (0-based vs 1-based)

- **이 맵 에디터 API / JSON 배열 좌표는 `0-based`** 다: `x` 는 `0 ~ width-1`, `y` 는 `0 ~ height-1`.
- 반면 **CM2 스크립트(`assets/epN/*.cm2` 의 `On(x, y)`, `Map::ChangeTile(x, y, t)`)와 공략집 좌표는 `1-based`** 다.
- 변환 공식: **`API 좌표 = CM2 좌표 - 1`**, **`CM2 좌표 = API 좌표 + 1`**.
  - 예: CM2 대본의 `On(25, 27)` 칸을 에디터 API 로 고치려면 `x: 24, y: 26` 을 수정한다.

---

## 레이어 구조 상세 (세밀한 커스텀 편집이 필요할 때)

원작 `0~55` 타일 외에 `Lore_A5.png` 나 `Lore_B.png` 의 개별 그래픽을 직접 조합할 때는 개별 레이어를 지정한다.

| layer 이름 | z | 의미 | 값 지정 방법 |
|---|---|---|---|
| `tile` | (통합) | **원작 타일 번호(0~55)** — `z0,z1,z2,z3,z5` 동시 적용 | `"tile": 0~55` |
| `ground` | 0 | 지면 (`Lore_A5.png`, 3페이지 384칸) | `"a5": 0~383` (원시값은 `1536 + a5`) |
| `decor` (`ground2`) | 1 | 걸어 다닐 수 있는 바닥 장식 (`Lore_B.png`) | `"b": 0~255` (`0` = 없음, 통행에 영향 없음) |
| `objLower` | 2 | 오브젝트 하단 (`Lore_B.png`, 가구·NPC 등) | `"b": 0~255` (`0` = 없음, **통행 판정 참여**) |
| `objUpper` | 3 | 오브젝트 상단 (`Lore_B.png`, 최우선 오브젝트) | `"b": 0~255` (`0` = 없음, **통행 판정 최우선**) |
| `shadow` (`light`) | 4 | 야간 빛/그림자 사분면 비트 | `"value": 0~15` (`0` = 항상 밝음, `15` = 야간 암전) |
| `region` (`action`) | 5 | **행동 오버라이드** (`HDTileAction.fromRegion`) | `"action": "EVENT"` 등 문자열 또는 `"value": 0~9` |

### 통행 및 상호작용 판정 우선순위 (`HDTileProperties.getUnitAction`)

`events[](EVENT/TALK/SIGN/ENTER)` > **`region`(L5, 1~9)** > `objUpper`(L3) > `objLower`(L2) > `ground`(L0, `a5 % 128`).
(`decor` L1 은 양탄자 같은 바닥 장식이라 통행 판정에 영향을 주지 않는다.)

- **L5 `region` 코드 (`0~9`)**:
  - `0` (`"AUTO"`): 오버라이드 없음 — 타일 그림의 기본 밴드 규칙을 따름
  - `1` (`"EVENT"`): 밟으면 CM2 `FLAG_EVENT` 실행 (통행 가능)
  - `2` (`"TALK"`): 부딪히면 CM2 `FLAG_TALK` 실행 (NPC, 통행 불가)
  - `3` (`"SIGN"`): 부딪히면 CM2 `FLAG_SIGN` 실행 (푯말, 통행 불가)
  - `4` (`"ENTER"`): 부딪히면 CM2 `FLAG_ENTER` 실행 (입구/문, 통행 불가)
  - `5` (`"BLOCK"`): 벽/장애물 (통행 불가)
  - `6` (`"MOVE"`): 일반 통행 가능 바닥
  - `7` (`"WATER"`), `8` (`"SWAMP"`), `9` (`"LAVA"`): 물 / 늪 / 용암 지형
- **Lore_A5 페이지 밴드 규칙 (`a5 % 128`)**:
  - `Lore_A5.png` 는 128칸(8열×16행) 단위의 여러 페이지로 구성되며 모든 페이지가 같은 띠 규칙을 따른다:
    `0~55 MOVE`, `56~59 WATER`, `60~61 SWAMP`, `62~63 LAVA`, `64~69 ENTER`, `70~71 CLIFF`, `72~127 BLOCK`.
- **Lore_B 오브젝트 밴드 규칙 (`1~255`)**:
  - `1~63 BLOCK`, `64~95 MOVE`, `96~111 BLOCK`, `112~123 SIGN`, `124~127 ENTER`, `128~143 TALK`, `144~239 MOVE`, `240~255 야간 그림자 예약(배치 금지)`.

---

## 주요 API 엔드포인트 요약

모든 에러는 `{"error": "...", "hint": "..."}` 로 반환된다. `hint` 가 있으면 그 안내대로 인자를 고쳐 재시도할 것.
`{file}` 자리에는 `"Map005.json"` 과 `"E1_Lava"` 둘 다 넣을 수 있다.

### 1. 현재 맵 / 목록 / 새 맵 생성
- `GET /api/ai/current` → 브라우저 에디터가 지금 열고 있는 맵 (`{file, lastSeenFile, ageSeconds, hint}`). 사용자가 "지금 맵"이라고 하면 가장 먼저 호출.
- `GET /api/ai/maps?episode=1&q=Lava` → 맵 목록 (`file`, `width`, `height`, `displayName`, `lore: {id, name, episode, key, title, type, defaultTile, cm2}`).
- `POST /api/ai/maps` → 새 Lore2026 맵 생성 + `MapInfos.json` + `tiletable.json` + 빈 `.cm2` 대본 자동 등록:
  ```json
  {
    "episode": 1,
    "key": "SecretCave",
    "type": "den",
    "title": "비밀 동굴",
    "width": 30,
    "height": 25
  }
  ```
  - `file` 을 생략하면 `Map069.json` 처럼 다음 번호가 자동 배정된다(`tools/lore_cm2_check` 호환).
  - `type` 은 `"town" | "keep" | "ground" | "den"` 중 하나이며, 유형에 맞는 기본 바닥 타일과 야간 암전(`den` → `shadow=15`)으로 초기 채움된다.

### 2. 조회 / 미리보기 / 검증
- `GET /api/ai/maps/{file}` → 맵 요약 + `tilePalette`(원작 타일 0~55 목록 및 사용 빈도) + 레이어 히스토그램.
- `GET /api/ai/maps/{file}/region?layer=tile&x=0&y=0&w=20&h=20` → 2D 배열 읽기 (`layer=ground&as=a5`, `layer=region&as=action` 지원).
- `GET /api/ai/maps/{file}/passability?x=0&y=0&w=20&h=20` → 최종 액션 이름(`MOVE`/`BLOCK`/`TALK`/...) 2D 배열.
- `GET /api/ai/maps/{file}/validate` → `{ok, issues}` 무결성 검사.
- `GET /api/ai/maps/{file}/preview.png?x=0&y=0&w=30&h=30&tile=16&coords=1&grid=1&night=0` → 렌더링 PNG (`coords=1` 눈금자·`grid=1` 격자로 정확한 좌표 판독 가능).
- `GET /api/ai/palette.png?kind=tile&file={file}` (또는 `?kind=a5&page=0`, `?kind=b`) → 번호가 찍힌 타일 팔레트 시트 PNG 한 장.
- `GET /api/ai/palette?file={file}` → 타일 카탈로그 JSON.
- `GET /api/ai/tile.png?a5=84` 또는 `?b=9` → 단일 타일 48×48 PNG.

### 3. 배치 편집 (`POST /api/ai/maps/{file}/edit`)
여러 변경을 **반드시 한 번의 요청 `ops` 배열**에 모아서 보낸다:
```json
{"ops":[
  {"op":"rect",      "layer":"tile", "x":5, "y":5, "w":10, "h":8, "tile":44},
  {"op":"setCells",  "layer":"tile", "x":6, "y":6, "rows":[[1,1,1],[1,44,1]]},
  {"op":"setAction", "x":7, "y":7, "action":"EVENT"},
  {"op":"clearCell", "x":10, "y":10, "w":2, "h":2},
  {"op":"rect",      "layer":"shadow", "x":5, "y":5, "w":10, "h":8, "value":0},
  {"op":"setDisplayName", "displayName":"비밀 동굴 B1"},
  {"op":"resize",    "width":40, "height":30}
]}
```
- `setCells` 에서 `layer: "tile"` 일 때 `-1` 또는 `null` 칸은 기존 타일을 그대로 건너뛴다(마스크 붙여넣기 가능).
