# Project Context & Developer Guide

이 문서는 **Lore 2026** 프로젝트의 개발 컨텍스트, 아키텍처 원칙, 그리고 진행 상황을 기록하여 언제든 작업을 재개할 수 있도록 돕는 **단일 진실 공급원(Single Source of Truth)** 입니다.

---

---

## 0. AI 행동 수칙 (AI Rules)
- **언어 (Language)**: 모든 대화, 주석, 문서, 진행 상황 설명은 반드시 **한국어**로 작성합니다.
- **참조 (Reference)**: 작업 시작 전 이 문서를 필독하여 아키텍처와 규칙을 준수합니다.

## 1. 프로젝트 개요 (Overview)
- **프로젝트 명**: Lore 2026 (Flutter)
- **목표**: 고전 Lore의 룩앤필을 재현하되, 현대적인 Flutter 엔진(Bonfire)을 사용하여 윈도우 데스크탑 환경에서 구동되는 타일 기반 RPG 개발.
- **타겟 플랫폼**: Windows Desktop (Client Area 고정: 800x600).

---

## 2. 아키텍처 및 컨벤션 (Architecture & Conventions)

### 2.1 아키텍처 패턴: MVVM (Model-View-ViewModel)
Flutter의 선언형 UI 특성에 맞춰 MVVM 패턴을 채택합니다.

- **Model (`lib/models/`)**: 
    - 순수한 데이터 구조 및 비즈니스 로직. 
    - UI나 Flutter 프레임워크에 대한 의존성을 최소화합니다.
    - 예: `MapData`, `PlayerStats`.
- **View (`lib/views/`)**: 
    - 사용자에게 보여지는 위젯(Widget).
    - 로직을 직접 처리하지 않고 `ViewModel`의 상태를 구독(Watch)하여 화면을 그립니다.
    - 예: `MapViewport`, `GameScreen`.
- **ViewModel (`lib/view_models/`)**: 
    - View의 상태(State)를 관리하고 Model과 상호작용.
    - `ChangeNotifier` 등을 사용하여 View에게 변경 사항을 알림.
    - 예: `MapViewModel` (현재 맵 로딩, 좌표 계산 등).

### 2.2 디렉토리 구조 (Directory Structure)
```
lib/
├── main.dart           # 앱 진입점 (DI 설정 및 글로벌 Provider 설정)
├── models/             # 데이터 모델
├── views/              # UI 위젯
├── view_models/        # 상태 관리 로직
├── assets/             # 에셋 로더 또는 상수 관리
└── game_components/    # Bonfire/Flame 관련 게임 오브젝트 (Player, Enemy 등)
```

### 2.3 에셋 및 렌더링 규칙 (Asset & Rendering Rules)
- **타일 크기**: **24x24 px** (모든 에셋은 이 그리드에 맞춰 제작/리사이징됨).
- **Map Zoom**: **1.0** (Native). Bonfire 카메라는 1.0으로 렌더링.
- **Viewport Scaling**: `MapViewport`에서 **`FittedBox (BoxFit.fill)`** 를 사용하여 내부 168px를 외부 336px로 자동 스케일링.
    - **중요**: 이 방식은 `Transform.scale`보다 위치 독립성이 뛰어나며, 부모 컨테이너 크기에 자동으로 맞춤.
    - **크기**: **336x336 px** (7타일 x 48px).
    - **위치**: Screen 기준 **(30, 30)**.
- **렌더링 품질**: 
    - 모든 스프라이트 및 이미지에 `FilterQuality.none` (Nearest Neighbor) 적용 필수.
    - 카메라 스무딩 비활성화 (`speed: double.infinity`) / `initPosition` 명시 필수.
- **이동 로직**:
    - **정수 단위 이동(Integer Movement)**: `Double Accumulator`를 사용하여 반드시 1.0 픽셀 단위로만 좌표를 변경 (Sub-pixel Jitter 방지).

### 2.4 유틸리티 (`utils/`)
- `resize_assets.dart`: 이미지 리사이징 도구.
- `make_transparent.dart`: 마젠타(#FF00FF) 및 유사 색상 투명 처리 도구.
- `check_dims.dart`: 이미지 차원 검증 도구.

### 2.5 게임 상태 및 흐름 아키텍처 (Game State & Flow Architecture)
게임의 실행 흐름을 명확히 정의하고, 각 단계(Stage) 간 데이터 전달을 보장하기 위한 시스템입니다.

#### 2.5.1 상태 정의 (States)
- **Title**: 게임 시작 전 대기 화면. (입력 대기)
- **Menu**: 게임 모드 선택 (새 게임, 이어하기, 종료 등).
- **Gameplay**: 실제 게임 구동 화면.

#### 2.5.2 데이터 전달 (Data Context)
각 상태 전환 시, 다음 단계 실행에 필요한 데이터를 `Context` 객체로 캡슐화하여 전달합니다.
- `GameStartContext`:
    - `isNewGame` (bool): 새 게임 여부.
    - `saveSlotId` (String?): 로드할 세이브 슬롯 ID (이어하기 시).
    - `initialMapId` (String?): 시작 맵 ID (옵션).

#### 2.5.3 아키텍처 흐름
```mermaid
graph TD
    Root[GameStateManager] -->|Show| Title[TitleScreen]
    Title -->|Input| Menu[MenuScreen]
    Menu -->|Select New| Game_New["Gameplay (New)"]
    Menu -->|Select Load| Game_Load["Gameplay (Load)"]
    Game_New -->|Quit| Root
    Game_Load -->|Quit| Root
```

---

## 3. 진행 상황 (Progress Log)

### 3.1 완료된 기능 (Completed)
- [x] **프로젝트 초기화**: Flutter + Bonfire 3.16.1 환경 구성.
- [x] **기본 게임 루프**: `GameScreen` -> `BonfireWidget` 구조 확립.
- [x] **에셋 파이프라인**: 24px 타일/스프라이트 적용, 투명도 배치 스크립트 확보.
- [x] **플레이어 시스템**:
    - 4방향 이동 (키보드 화살표).
    - 정수 단위 이동 로직 (Anti-Jitter).
    - 초기 위치 정렬 (Camera initPosition 보정).
- [x] **UI 시스템 (1차)**:
    - Viewport 아키텍처 (336x336px 윈도우).
    - Global Scaling 지원 (현재 1.0).
    - Window Size 고정 (800x600, Resizable=False).

- [ ] **렌더링 최적화**:
    - [x] Zoom 1.0 + Scale 2.0 재적용 (사용자 요청).

### 3.3 예정된 작업 (Backlog)
- [ ] **UI 확장**: Foreground 이미지 적용, 우측 Status 패널 구현.
- [ ] **맵 데이터 확장**: 실제 Lore 맵 데이터 연동.
- [ ] **대화 시스템**: NPC 상호작용 UI.

---
*이 문서는 프로젝트가 진행됨에 따라 지속적으로 업데이트되어야 합니다.*
