# API 매뉴얼 (OpenAPI 3.0.3 & MCP)

이 도구의 HTTP API는 **[OpenAPI 3.0.3](https://spec.openapis.org/oas/v3.0.3) 표준 문서**로 정의되어 있습니다: [openapi.yaml](openapi.yaml).

> **AI 에이전트라면**: 스펙과 별개로 도메인 규칙 및 **3단계 빠른 편집 레시피**는 서버의 `GET /api/ai` ([AI_GUIDE.md](AI_GUIDE.md))가 반환합니다. 편집 전에 반드시 `GET /api/ai` (또는 MCP `get_guide`)를 먼저 호출하세요.

## 빠른 시작 (curl — 저비용 AI / 스크립트 표준 흐름)

```bash
# 1. dev 서버 실행 (별도 터미널)
cd tools/mapEditor && pnpm dev

# 2. 도메인 가이드 읽기
curl -s http://localhost:5310/api/ai

# 3. 맵 요약 + 이 맵의 원작 타일(0~55) 목록 확인 (논리 이름 E1_CastleLore 바로 사용 가능)
curl -s http://localhost:5310/api/ai/maps/E1_CastleLore

# 4. 영역을 원작 타일 번호(0~55) 2D 배열로 읽기
curl -s "http://localhost:5310/api/ai/maps/E1_CastleLore/region?layer=tile&x=10&y=10&w=8&h=8"

# 5. 배치 편집 (원작 타일 44=기본 바닥, 23=푯말, 0=숨은 이벤트)
curl -s -X POST http://localhost:5310/api/ai/maps/E1_CastleLore/edit \
  -H "Content-Type: application/json" \
  -d '{"ops":[{"op":"rect","layer":"tile","x":10,"y":10,"w":4,"h":4,"tile":44},{"op":"set","layer":"tile","x":11,"y":11,"tile":23}]}'

# 6. 무결성 검증 + 좌표 눈금자가 포함된 PNG 미리보기
curl -s http://localhost:5310/api/ai/maps/E1_CastleLore/validate
curl -s "http://localhost:5310/api/ai/maps/E1_CastleLore/preview.png?x=8&y=8&w=12&h=12&tile=24&coords=1&grid=1" -o preview.png

# 7. 이 맵의 타일 번호표(0~55) 이미지 한 장 받기
curl -s "http://localhost:5310/api/ai/palette.png?kind=tile&file=E1_CastleLore" -o palette.png
```

## OpenAPI 활용

- **Swagger / Redoc 문서 빌드**: `npx @redocly/cli build-docs openapi.yaml -o api-docs.html`
- **OpenAPI Tool Calling 연동**: OpenAI / Gemini / 오픈소스 LLM 프레임워크(OpenWebUI, Dify, LangChain 등)에 `openapi.yaml`의 `/api/ai/*`(`AI` 태그) 경로를 그대로 Tool 스키마로 등록하면 저비용 모델도 HTTP 도구로 바로 맵을 수정할 수 있습니다.

## MCP 도구 목록 (18종 — [mcp/server.mjs](mcp/server.mjs))

| 도구 | 설명 |
|---|---|
| `get_guide` | Lore2026 맵 구조와 3단계 편집 레시피 조회 |
| `current_map` | 브라우저 에디터에 현재 열려 있는 맵 조회 |
| `list_maps` | 맵 목록 조회 (`episode`, `q` 검색 지원) |
| `create_map` | 새 맵 생성 + `MapInfos.json` + `tiletable.json` + `.cm2` 자동 등록 |
| `map_summary` | 맵 크기, Lore 메타데이터, `tilePalette`(0~55), 레이어 통계 |
| `read_region` | 2D 타일 배열 조회 (`layer="tile"` 권장) |
| `edit_map` | 배치 편집 (`set`, `rect`, `fill`, `setCells`, `setAction`, `clearCell`, `resize`, `setDisplayName`) |
| `passability` | 최종 통행/상호작용 판정 2D 배열 조회 |
| `validate_map` | 레이어 범위·region·cm2·이벤트 무결성 검증 |
| `get_palette` | 팔레트 카탈로그 JSON 조회 |
| `palette_sheet` | **번호가 찍힌 타일 팔레트 시트 PNG 한 장 반환** (`tile` / `a5` / `b`) |
| `preview` | **좌표 눈금자(`coords`)·격자(`grid`) 포함 맵 미리보기 PNG 반환** |
| `tile_image` | 단일 타일 48×48 PNG 반환 |
| `list_events` / `get_event` / `create_event` / `update_event` / `delete_event` | 정적 JSON 이벤트 CRUD |
