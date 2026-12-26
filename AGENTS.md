# Lore2026 프로젝트 AI 작업 규칙

이 파일은 Antigravity, Codex, Claude Code, Cursor, GitHub Copilot 등 모든 AI 에이전트가 공통으로 따야 하는 프로젝트 규칙의 정본(Single Source of Truth)입니다.

## 1. 맵 추가·수정·조회 규칙 (필수)

- **맵 에디터(OpenAPI / MCP / 웹 UI)만 사용한다.**
  - `lore2026_app/assets/maps/Map*.json` 및 `MapInfos.json`의 맵 데이터를 직접 수동 편집하거나 별도 스크립트로 덮어쓰지 않는다.
  - 맵 조회·편집·신규 맵 생성·검증은 반드시 `tools/mapEditor`의 **OpenAPI (`http://127.0.0.1:5310/api/ai/...`, `vite.config.ts` 기본 포트 5310)** 또는 **MCP 서버 (`tools/mapEditor/mcp/server.mjs`)** — 사람이 직접 편집할 때는 웹 UI — 를 통해서만 수행한다.
  - 맵 에디터 서버가 꺼져 있으면 먼저 `pnpm --dir tools/mapEditor dev`로 실행하고, 작업 전 `GET /api/ai` (또는 `tools/mapEditor/AI_GUIDE.md`)와 `tools/mapEditor/openapi.yaml`을 확인한다.
- **표준 아틀라스 + 표준 6레이어 RPG Maker MV 포맷만 사용한다.**
  - 새로운 지형·오브젝트·개구부(창살·카운터·창문 등)를 Dart 코드로 절차적 렌더링하거나 좌표 하드코딩으로 덮어쓰지 않는다.
  - 비표준 커스텀 JSON 필드를 맵 파일에 추가하지 않는다.
  - 새 그래픽이 필요하면 표준 아틀라스(`lore2026_app/assets/images/Lore_A5.png` 또는 `Lore_B.png`)의 빈 슬롯에 48×48 타일로 추가하고, 맵 JSON의 표준 6레이어(`L0~L5`)로만 참조한다.
  - 이동은 막고 시선·대화만 통과하는 개구부 속성은 아틀라스 개구부 슬롯(`A5#344~#349`) 또는 표준 `L5 region 10 (OPENING)`으로 표현한다.
- **수정 후 검증한다.**
  - 맵 편집을 마치면 `GET /api/ai/maps/<맵>/validate`로 오류 0건을 확인하고, 필요 시 `preview.png`로 시각 결과를 점검한다.

## 2. 공통 작업 및 협업 규칙 (필수)

- **언어 및 커밋·이슈**:
  - 모든 답변은 **한국어**로 한다.
  - `git commit`은 사용자가 명시적으로 요청할 때만 수행하며, 커밋 메시지는 **한국어 한 줄**로 작성한다.
  - GitHub 이슈·PR 생성 시 담당자(assignee)는 항상 `smgal`로 지정한다.
  - 새 하위 에이전트(sub agent)를 임의로 정의·생성하지 않는다.
- **원작 고증 원칙**:
  - 원작 동작의 정본은 원작 Pascal 소스(`lore2026_app/reference/pascal_utf8/`, 원본 저장소 `LoreTrilogy_1993`)다. 기획서·공략집과 다르면 소스를 따른다.
  - 원작 동작을 언급할 때는 반드시 소스를 열어 **파일명과 줄 번호**를 함께 제시한다. 찾지 못했으면 「찾지 못했다」고 쓰고 단정해 「없다」고 쓰지 않는다.
- **좌표계 및 UI 텍스트**:
  - CM2 대본 좌표는 **1-based**, 엔진 내부 및 맵 에디터 API 좌표는 **0-based**다.
  - UI 위젯에서는 생 `Text(` 대신 다국어 어댑터(`HDText`)를 사용한다.
- **인계 문서 운영 규칙 (토큰 절약)**:
  - `lore2026_app/HANDOFF.md`는 **현재 진행 중인 작업과 미완료 백로그만 담는 슬림 상태판(50~80줄 이내)**으로 유지한다. 완료된 과거 일지를 계속 덧붙이지 말고 덮어쓰거나 필요 시 `lore2026_app/docs/handoff_archive.md`로만 옮긴다.

## 3. 작업 도메인별 참조 문서 (해당 작업 시에만 열람)

평소에는 컨텍스트 절약을 위해 아래 문서를 미리 다 읽지 않고, **해당 도메인 작업을 수행할 때만** 열어서 규칙을 따른다.

| 작업 도메인 | 필독 문서 경로 | 핵심 내용 |
| :--- | :--- | :--- |
| 현재 진행 상태 · 다음 할 일 확인 | `lore2026_app/HANDOFF.md` | 직전 작업 상태, 미완료 검증·기획 백로그 |
| 다국어 번역 · 고유명사 · NPC 호칭 | `lore2026_app/docs/localization.md` | 카탈로그·용어집 동기화, **`지니어스 기` 천재 금칙**, 의도적 현지화 명칭(`Malveil`, `Cave of Vigilance`, `小帝国(城)` 등) |
| CM2 스크립트 · 대본 작성 | `lore2026_app/CM2_GUIDE.md` | CM2 문법, 조사 치환, NPC 독립 대화, `PressAnyKey` 규격 |
| 테스트 · 웹/PWA 빌드 · CDP 브라우저 점검 | `lore2026_app/docs/dev_workflow.md` | 테스트/분석 명령어, 헤드리스 Chrome 캡처, 엔진 함정 |
| 탐험 초능력 / 공중 부상 / 조우·전투 기획 | `lore2026_app/docs/esper_field_design.md`<br>`lore2026_app/docs/levitate_design.md`<br>`lore2026_app/docs/encounter_design.md` | 각 시스템 확정 기획 및 세부 공식 (`packages/lore_battle/CONTRACT.md` 포함) |
| 앱 전체 아키텍처 / 종족 문자 도안 | `lore2026_app/ARCHITECTURE.md`<br>`lore2026_app/DRACONIAN.md` · `TROLL.md` · `KOBOLD.md` | 레이어·클래스 구조 및 4종족 문자 규칙 |
