# Lore2026 맵 에디터

`lore2026_app/assets/maps/*.json` 과 `MapInfos.json`, `tiletable.json` 을 **브라우저 UI** 와 **OpenAPI / MCP (저비용 AI 친화형 API)** 양쪽으로 읽고·생성하고·수정하는 로컬 웹 맵 에디터입니다.

## 문서

| 문서 | 대상 | 내용 |
|---|---|---|
| **이 파일** | 처음 보는 사람 | 실행 방법, MCP 연결, 전체 구조 |
| [USER_MANUAL.md](USER_MANUAL.md) | 브라우저 UI로 직접 편집하는 사람 | 화면 구성, 원작 타일(0~55) 팔레트, 단축키 |
| [API_MANUAL.md](API_MANUAL.md) + [openapi.yaml](openapi.yaml) | OpenAPI / HTTP 클라이언트로 제어하는 AI·스크립트 | OpenAPI 3.0.3 스펙과 curl 빠른 시작 |
| [AI_GUIDE.md](AI_GUIDE.md) | MCP / 경량 LLM 에이전트 | `GET /api/ai`가 반환하는 **3단계 빠른 편집 레시피**와 도메인 규칙 |
| [DEVLOG.md](DEVLOG.md) | 이 도구를 유지보수할 개발자 | Hadar2026 대비 Lore2026 개조 내역 및 설계 근거 |

## 실행

```bash
cd tools/mapEditor
pnpm install
pnpm dev        # http://localhost:5310
```

- 기본 대상은 `../../lore2026_app/assets` 입니다. 다른 경로를 편집하려면 `LORE_ASSETS=/path/to/assets pnpm dev` 로 지정합니다.
- URL 파라미터 지원: `http://localhost:5310/?map=E1_CastleLore&night=1&light=1`

## 저비용 AI가 실수 없이 편집할 수 있는 핵심 설계

1. **`layer: "tile"` (원작 타일 `0~55` 통합 읽기/쓰기)**
   - 5개 레이어(`L0` 지면, `L1` 바닥 장식, `L2`/`L3` 오브젝트, `L5` 행동 오버라이드)를 AI가 따로 계산하다 실수하지 않도록, `tiletable.json` 기반 `tile: 0~55` 숫자 하나로 원자적 조회(`read_region`)와 편집(`edit_map`)을 지원합니다.
2. **논리 이름(`E1_Lava`, `E1_CastleLore`) 직접 호출**
   - `MapInfos.json` 을 먼저 뒤져 `Map005.json` 번호를 찾지 않아도 모든 API에서 `E1_Lava` 와 `Map005.json` 둘 다 바로 인식합니다.
3. **한 장짜리 번호표 시트(`palette.png`) & 좌표 눈금자(`preview.png?coords=1&grid=1`)**
   - 타일을 수십 번 조회하지 않고 이미지 한 장으로 타일 번호를 확인하며, 미리보기 상단·좌측에 `0, 5, 10...` 좌표 눈금자를 찍어 경량 비전 모델의 칸 세기 오차를 방지합니다.
4. **원클릭 새 맵 등록 (`POST /api/ai/maps` / UI `+ 새 맵`)**
   - 다음 `MapNNN.json` 번호 자동 배정 + `MapInfos.json` + `tiletable.json` + 빈 `assets/epN/<Key>.cm2` 대본 생성까지 한 번에 처리하여 `lore_cm2_check` 와 `flutter test` 가 즉시 통과합니다.

## MCP 서버 등록 예시

먼저 터미널에서 `cd tools/mapEditor && pnpm dev` 로 서버(`http://localhost:5310`)를 띄운 뒤, 사용하는 AI 도구의 MCP 설정에 아래를 등록합니다:

```json
{
  "mcpServers": {
    "lore-map-editor": {
      "command": "node",
      "args": ["c:/_GIT_2026/Lore2026/tools/mapEditor/mcp/server.mjs"],
      "env": {
        "LORE_EDITOR_URL": "http://localhost:5310"
      }
    }
  }
}
```

## 검증

```bash
cd tools/mapEditor
pnpm check      # TypeScript 타입 검사
pnpm test       # 68개 실제 맵 역산·임시 복사본 API 라운드트립 자동 테스트
pnpm build      # 프로덕션 번들 빌드 검증
```
