# Lore2026 프로젝트 AI 작업 규칙

이 파일은 Antigravity, Codex, Claude Code, Cursor, GitHub Copilot 등 모든 AI 에이전트가 공통으로 따라야 하는 프로젝트 규칙의 정본(Single Source of Truth)입니다.

## 1. 맵 추가·수정·조회 규칙 (필수)

- **맵 에디터(OpenAPI / MCP / 웹 UI)만 사용한다.**
  - `lore2026_app/assets/maps/Map*.json` 및 `MapInfos.json`의 맵 데이터를 직접 수동 편집하거나 별도 스크립트로 덮어쓰지 않는다.
  - 맵 조회·편집·신규 맵 생성·검증은 반드시 `tools/mapEditor`의 **OpenAPI (`http://127.0.0.1:5173/api/ai/...`)** 또는 **MCP 서버 (`tools/mapEditor/mcp/server.mjs`)** — 사람이 직접 편집할 때는 웹 UI — 를 통해서만 수행한다.
  - 맵 에디터 서버가 꺼져 있으면 먼저 `pnpm --dir tools/mapEditor dev`로 실행하고, 작업 전 `GET /api/ai` (또는 `tools/mapEditor/AI_GUIDE.md`)와 `tools/mapEditor/openapi.yaml`을 확인한다.
- **표준 아틀라스 + 표준 6레이어 RPG Maker MV 포맷만 사용한다.**
  - 새로운 지형·오브젝트·개구부(창살·카운터·창문 등)를 Dart 코드로 절차적 렌더링하거나 좌표 하드코딩으로 덮어쓰지 않는다.
  - 비표준 커스텀 JSON 필드를 맵 파일에 추가하지 않는다.
  - 새 그래픽이 필요하면 표준 아틀라스(`lore2026_app/assets/images/Lore_A5.png` 또는 `Lore_B.png`)의 빈 슬롯에 48×48 타일로 추가하고, 맵 JSON의 표준 6레이어(`L0~L5`)로만 참조한다.
  - 이동은 막고 시선·대화만 통과하는 개구부 속성은 아틀라스 개구부 슬롯(`A5#344~#349`) 또는 표준 `L5 region 10 (OPENING)`으로 표현한다.
- **수정 후 검증한다.**
  - 맵 편집을 마치면 `GET /api/ai/maps/<맵>/validate`로 오류 0건을 확인하고, 필요 시 `preview.png`로 시각 결과를 점검한다.

## 2. 공통 작업 원칙

- 자세한 작업 맥락과 인계 규칙은 `lore2026_app/HANDOFF.md`를 따른다.
- 답변은 한국어로 하고, `git commit`은 사용자가 명시적으로 요청할 때만 수행한다.
