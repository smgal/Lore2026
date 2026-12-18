# Lore 2026

또 다른 지식의 성전 3부작을 실행하는 Flutter 프로젝트입니다.

<img width="797" height="479" alt="Lore2026_1217" src="https://github.com/user-attachments/assets/6f39d642-b4bb-420e-b1ae-482d8a11c00d" />

## 실행

저장소 루트에서 아래 명령을 실행합니다. Flutter SDK와 Chrome이 필요합니다.

```sh
cd lore2026_app
flutter pub get
flutter run -d chrome
```

웹 릴리스는 같은 디렉터리에서 `flutter build web --release`로 생성합니다. 하위 경로에 게시할 때는 배포 경로를 `--base-href`로 지정합니다.

## 코드와 문서

- [앱 README](lore2026_app/README.md)에서 개발자 모드와 장면 자료를 확인합니다.
- [HTML 설계서](lore2026_app/ARCHITECTURE.html)와 [Markdown 설계서](lore2026_app/ARCHITECTURE.md)에 클래스, 호출 순서, 상태 소유권이 나와 있습니다.
- `packages/`에는 CM2 해석기와 Lore의 월드·전투 규칙 및 문장 패키지가 있습니다.
- `tools/lore_cm2_check/`는 CM2 대본 검사기입니다. `tools/lore_import/`의 지도 변환 도구를 다시 실행할 때는 원작 공략 자료와 Hadar의 기반 타일 이미지가 필요합니다. 이미 변환된 지도와 이미지는 앱 애셋으로 포함되어 있습니다.

## 검증

`lore2026_app/`에서 `flutter analyze --no-fatal-infos`와 `flutter test`를 실행합니다. CM2 검사기는 아래처럼 실행합니다.

```sh
cd tools/lore_cm2_check
dart pub get
dart run bin/check.dart --assets ../../lore2026_app/assets
```

코드와 애셋의 출발점은 [Hadar2026의 분리 기준 커밋](https://github.com/smgal/Hadar2026/tree/8bb5366f9eb78257c88fb9ce26065c45bd4f6c2f)입니다. 지도 재변환에 필요한 기반 타일은 그 커밋의 [Hadar 이미지 디렉터리](https://github.com/smgal/Hadar2026/tree/8bb5366f9eb78257c88fb9ce26065c45bd4f6c2f/hadar2026_app/assets/images)에서 찾을 수 있습니다.
