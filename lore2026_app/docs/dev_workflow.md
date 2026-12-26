# 개발·검증 환경 및 엔진 주의사항

이 문서는 로컬 테스트, 웹/오프라인 빌드, 헤드리스 Chrome(CDP) 화면 점검, 그리고 엔진·대본 수정 시 주의해야 할 기술 규칙을 정리한 참조 문서입니다.

---

## 1. 원작 Pascal 소스 참조 규칙

- **원작 동작의 정본**: https://github.com/smgal/LoreTrilogy_1993 (`1부 LORE_1993_src`, `2부 DARK_1994_src`, `3부 MYST_1995_src`)
  - 기획서(`~/_GIT/SMG_GameDesignVault/LORE_TRILOGY/GameDesign`)·공략집·기억과 다르면 원작 Pascal 소스를 따른다.
  - 로컬 UTF-8 변환 참조본은 `lore2026_app/reference/pascal_utf8/`에 있다(원본 파일은 **조합형 한글**이므로 `cp949`가 아닌 Python `bytes.decode('johab')`로 읽는다).
  - 원작 동작을 근거로 들 때는 반드시 소스 파일을 열어 **파일명과 줄 번호**를 함께 제시한다. 확인하지 못했으면 「찾지 못했다」고 적고 단정해 「없다」고 쓰지 않는다.
  - 원작 고증 예외 예시: 1부 오프닝의 「제작자  안 영기  드림」(`LOREHELP.PAS:27`)처럼 원작이 띄어쓰기를 혼용한 곳은 줄마다 원작 표기를 존중한다.

---

## 2. 테스트 및 정적 검사 명령

```powershell
# 1) 앱 테스트 및 정적 분석 (lore2026_app 폴더)
Push-Location lore2026_app
flutter test --no-pub
flutter test --no-pub test/dev/          # 개발자 모드 165개 장면 검증
flutter analyze --no-pub --no-fatal-infos
Pop-Location

# 2) 하위 패키지 테스트 (필요한 패키지 폴더에서 실행)
# 대상: packages/lore_world, lore_world_text, lore_battle, lore_battle_text, lore_battle_power, cm2_script
Push-Location packages/lore_world
dart test
Pop-Location

# 3) CM2 대본 정적 검사 (tools/lore_cm2_check 폴더)
Push-Location tools/lore_cm2_check
dart run bin/check.dart --assets ../../lore2026_app/assets
Pop-Location

# 4) 다국어 카탈로그 및 용어집 정합성 검사 (저장소 루트)
dart '--packages=packages/lore_world_text/.dart_tool/package_config.json' tools/lore_language_catalog.dart --check
```

---

## 3. 웹 서버 · 오프라인(PWA) 빌드 · 브라우저(CDP) 점검

### 로컬 웹 서버 실행 (`lore2026_app` 폴더)
```powershell
flutter run -d web-server --release --web-hostname=127.0.0.1 --web-port=5320
# 접속: http://127.0.0.1:5320/?dev=1
```

### GitHub Pages 동일 조건 오프라인 빌드 점검 (`lore2026_app` 폴더)
```powershell
flutter build web --release --no-web-resources-cdn --pwa-strategy=none --base-href /Lore2026/
python tool/prepare_offline_web.py
```
- `build/web`을 로컬 서버 `/Lore2026/` 경로로 서빙한 뒤, **오프라인 준비 완료** 표시 확인 후 네트워크를 끊고 `/Lore2026/?dev=1` 재접속을 확인한다.

### 헤드리스 Chrome + CDP 조종 (`lore2026_app/tool/cdp.mjs`)
- 사용자의 기본 브라우저를 건드리지 않고 별도 임시 프로필의 헤드리스 Chrome(포트 `9333`)을 띄워 점검한다.
```powershell
$profile = Join-Path ([IO.Path]::GetTempPath()) ('lore-chrome-' + [Guid]::NewGuid())
$url = 'http://127.0.0.1:5320/?dev=1'
Start-Process -FilePath 'C:/Program Files/Google/Chrome/Application/chrome.exe' -WindowStyle Hidden -ArgumentList @('--headless', '--remote-debugging-port=9333', "--user-data-dir=$profile", '--window-size=1360,900', $url)

# 키 입력 및 스크린샷 예시 (Node 22 내장 WebSocket 사용)
node tool/cdp.mjs nav "http://127.0.0.1:5320/?dev=1" 7000 -- key ArrowDown 3 -- key Enter -- sleep 800 -- shot $env:TEMP/shot.png

# 재빌드 후에는 브라우저 캐시를 비우고 새로고침해야 새 main.dart.js가 반영됨
node tool/cdp.mjs cdp Network.enable -- cdp Network.setCacheDisabled '{"cacheDisabled":true}' -- cdp Page.reload '{"ignoreCache":true}' -- sleep 7000
```
- **개발자 모드 단축키**:
  - 타이틀 하단 `[개발] 개발자 모드 켜기` 또는 URL `?dev=1` / `--dart-define=LORE_DEV=true`
  - 필드에서 `Tab`: 개발자 페이지 열기/닫기 (장면 이동, 레벨/능력치/숙련도 조절, 플래그 검색·토글, 무작위 조우 토글)
  - 개발자 모드 중 `F8` / `Shift+F8`: 표시 언어 실시간 순환 감수 (일반 모드에서는 비활성)

---

## 4. 엔진 · 대본 · UI 핵심 규칙과 함정

- **좌표계 차이 (매우 중요)**:
  - **CM2 대본 좌표**: **1-based** (`(1, 1)`부터 시작)
  - **엔진 내부 (`pendingNavigation`) 및 맵 에디터 OpenAPI (`/api/ai/...`)**: **0-based** (`API = CM2 - 1`)
  - 맵 에디터 dev 서버(`pnpm --dir tools/mapEditor dev`)의 기본 포트는 `tools/mapEditor/vite.config.ts` 기준 **`5310`**이다.
- **맵 상태 복원 원리**:
  - 다른 맵의 타일 변경은 세이브에 직접 저장하지 않고, 맵 진입 시 `FLAG_MAP`이 진행 플래그를 보고 다시 칠한다. 따라서 특정 시점은 `플래그 + 변수 + 일행 + 좌표 + 시각`만으로 재현된다.
- **CM2 동사 추가 시**:
  - `lore2026_app/assets/common/cm2_symbols.json`에도 반드시 등록해야 정적 검사기와 앱이 인식한다(상세: `lore2026_app/CM2_GUIDE.md`).
  - 일반 결과는 `Result`, 진행 기록에도 남길 보상은 `Notice`를 쓰며, 사건 끝에 관례적으로 불필요한 `PressAnyKey()`를 붙이지 않는다.
- **UI 레이아웃 측정 주의**:
  - 대화창 페이지당 줄 수는 `HDFlutterUiHost.linesPerPage`가 `console_panel.dart`의 여백·간격으로 계산하므로 패널 여백 변경 시 함께 맞춘다.
  - 선택창 너비는 해당 위치의 `DefaultTextStyle`(자간 포함)을 기준으로 측정해야 글자가 잘리지 않는다.
  - 프레젠테이션 레이어에서는 일반 Flutter `Text(` 대신 반드시 `HDText`(또는 표시 어댑터)를 사용해야 다국어 카탈로그 검사를 통과한다.
