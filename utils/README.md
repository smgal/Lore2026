# 유틸리티 스크립트 (Utility Scripts)

이 디렉토리는 프로젝트 개발 및 유지보수에 사용되는 보조 스크립트들을 포함합니다.

## 포함된 스크립트

### 1. `resize_assets.dart`
이미지 파일을 32x32 픽셀로 리사이징하는 Dart 스크립트입니다.
Bonfire 엔진에서 타일 크기에 맞지 않는 고해상도 에셋을 사용할 때 발생하는 렌더링 문제를 해결하기 위해 사용됩니다.

- **사용법**:
  ```bash
  dart run utils/resize_assets.dart
  ```
- **의존성**:
  - `image` 패키지가 필요합니다 (`pubspec.yaml`의 dev_dependencies 확인).
- **대상 파일**:
  - `assets/images/grass.png`
  - `assets/images/player.png`

### 2. `resize_assets.py`
`resize_assets.dart`와 동일한 기능을 수행하는 Python 버전입니다. Dart 환경 구성이 어렵거나 Python이 더 편한 경우 사용할 수 있습니다.

- **사용법**:
  ```bash
  python utils/resize_assets.py
  ```
- **의존성**:
  - Python 3.x
  - Pillow 라이브러리 (`pip install Pillow`)

### 3. `check_dims.dart`
이미지 파일의 해상도(너비, 높이)를 확인하는 스크립트입니다. 타일셋 레이아웃 계산 등에 유용합니다.

- **사용법**:
  ```bash
  dart run utils/check_dims.dart
  ```
- **의존성**:
  - `image` 패키지.

### 4. `make_transparent.dart`
이미지에서 특정 색상(마젠타: `#FF00FF`)을 투명(Alpha 0)으로 변환하는 스크립트입니다.
게임 엔진에서 투명도를 제대로 처리하지 못하는 비트맵 에셋을 전처리할 때 사용합니다.

- **사용법**:
  ```bash
  dart run utils/make_transparent.dart
  ```
- **대상 파일**:
  - `assets/images/lore_sprite_32.bmp` -> `assets/images/lore_sprite_32_transparent.png`
- **의존성**:
  - `image` 패키지.
### 5. `format_map.py`
Tiled 맵 데이터(`map.json`)를 20x20 행렬 형태로 보기 좋게 포맷팅(Human-Readable)해주는 스크립트입니다.
자동 포맷팅 도구에 의해 일렬로 나열되는 것을 방지하고, 맵 데이터를 직관적으로 수정할 수 있게 돕습니다.

- **사용법**:
  ```bash
  python utils/format_map.py
  ```
- **기능**:
  - `assets/images/map.json`을 읽어서 `data` 배열을 20개씩 줄바꿈.
  - 각 숫자를 `%2d`(2자리 공백 패딩)로 정렬.
