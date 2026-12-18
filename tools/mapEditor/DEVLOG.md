# 제작 및 이식 일지 (`Lore2026/tools/mapEditor`)

이 도구는 `Hadar2026/tools/mapEditor` 를 기반으로 `Lore2026` 의 맵 구조와 **저비용 AI(MCP / OpenAPI) 편집 편의성**에 맞춰 개조한 버전이다.

## Hadar2026 대비 변경된 핵심 사항

1. **`Lore_A5.png` 동적 다중 페이지 지원 (`src/rules.ts`, `src/tilesets.ts`, `server/store.ts`, `src/palette.ts`)**
   - 기존 `A5_COUNT = 128` 고정 제한을 제거하고 실제 `Lore_A5.png` 크기(`384×2304`, 3페이지 384칸, 향후 페이지 추가 시 자동 확장)를 동적으로 읽는다.
   - `tileAction(ixTile)` 에 `ixTile % 128` 페이지 모듈러 연산을 적용해 `lore2026_app` 의 `HDTileProperties._getTileAction` 과 완전히 일치시켰다.

2. **`L1` 바닥 장식(`ixDecor`) 및 `L2`·`L5` 통행 판정 정합성 확보 (`src/rules.ts`, `src/renderer.ts`, `server/preview.ts`)**
   - `L1(z1)` 레이어를 미사용 A5 가 아닌 `Lore_B.png` 바닥 장식(`decor`)으로 렌더링하고 검증하도록 수정했다 (`MapTileSprites.renderGround` 와 일치).
   - 통행 판정(`unitAction`) 우선순위를 `events[](EVENT/TALK/SIGN/ENTER)` > `L5 region(1~9)` > `L3 objUpper` > `L2 objLower` > `L0 ground` 로 맞춰, `events[]` 없이 `region` 과 `L2` NPC 를 쓰는 로어 맵 68개 전부의 통행·상호작용 표시가 실제 게임과 일치한다.

3. **`tiletable.json` 원작 타일(`0~55`) 통합 읽기/쓰기 엔진 (`src/tiletable.ts`, `server/ai_api.ts`, `src/palette.ts`)**
   - 저비용 AI 나 사람이 5개 레이어(`z0,z1,z2,z3,z5`)를 따로 맞추다 잔여 오브젝트나 `region` 비트를 남기는 실수를 원천 차단하기 위해 가상 레이어 `layer: "tile"` 을 도입했다.
   - `tile_table.dart` 의 `TileTable.entry` 와 `TileTable.numberOf` 를 그대로 포팅해 68개 맵 모든 칸을 `0~55` 원작 번호로 역산(`read_region?layer=tile`)하고 스탬프처럼 한 번에 기록(`edit_map`)할 수 있다.

4. **저비용 AI 친화형 API / 시각 보조 기능 (`server/ai_api.ts`, `server/preview.ts`, `mcp/server.mjs`)**
   - 모든 맵 경로에서 파일명(`Map005.json`)뿐 아니라 논리 이름(`E1_Lava`)을 직접 허용해 `MapInfos.json` 선조회 단계를 줄였다.
   - `GET /api/ai/palette.png` 로 번호가 찍힌 타일 컨택트 시트 한 장을 생성하고, `preview.png?coords=1&grid=1` 로 3×5 비트맵 좌표 눈금자를 그려 비전 모델의 좌표 오독을 방지했다.
   - `POST /api/ai/maps` (및 UI `+ 새 맵` 모달)가 `MapNNN.json` 자동 배정, `MapInfos.json` 로어 필드, `tiletable.json` 항목, 빈 `assets/epN/<Key>.cm2` 생성을 원자적으로 처리해 `tools/lore_cm2_check` 와 `flutter test` 호환을 보장한다.
