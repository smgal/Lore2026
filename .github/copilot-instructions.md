# GitHub Copilot Instructions

이 저장소의 전체 AI 작업 규칙 정본은 루트의 `AGENTS.md`입니다. 작업 전 `AGENTS.md`를 반드시 따르세요.

## 핵심 규칙 요약
- `lore2026_app/assets/maps/Map*.json`을 직접 편집하지 말고, `tools/mapEditor`의 OpenAPI(`http://127.0.0.1:5310/api/ai/...`) 또는 MCP(`tools/mapEditor/mcp/server.mjs`)로만 수정·저장하세요. (가이드: `tools/mapEditor/AI_GUIDE.md`)
- 새 지형·스프라이트는 코드로 덧그리거나 비표준 JSON 필드를 만들지 말고, `Lore_A5.png` / `Lore_B.png` 아틀라스 + 표준 6레이어 JSON(`L0~L5`, 개구부는 `region 10`)으로만 표현하세요.
- 다국어 번역·고유명사 수정 시 `lore2026_app/docs/localization.md`와 `tools/lore_translation_terms.json`을 따르세요.
- 답변은 한국어로 하고, `git commit`은 사용자가 요청할 때만 한국어 한 줄 메시지로 수행하세요.
