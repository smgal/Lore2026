# 드라코니안 문자 · Lore Draconian 1.100

개발 메뉴의 **종족 언어 설정**에서 드라코니안 글과 말을 각각 바꾸면 ‘돌아가라!’가 전환된다. CM2에는 한국어로 `{dra:글:용의 신전}`, `{dra:말:돌아가라!}`처럼 적는다. 긴 이름은 draconian이다. DRACO_SCRIPT와 DRACO_SPEECH를 각각 확인한다. 이 버전은 글꼴, 변환기와 개발 예문까지 적용했다. 본편 대사의 언어는 기존 대본을 유지한다.

## 읽는 법

왼쪽에서 오른쪽으로 자음을 잇는다. 첫머리는 짧은 갈고리, 가운데는 양쪽 연결선, 마지막은 아래로 휘는 꼬리다. 단독은 첫머리와 같다. 공백, 기호, 숫자와 영문에서 끊는다. 모음은 초성의 위아래에 펜을 들어 따로 쓴다. 받침에는 모음이 없다.

| 위쪽 | 아래쪽 | 가획 |
|---|---|---|
| ㅏ 오른쪽, ㅓ 왼쪽 | ㅗ 오른쪽, ㅜ 왼쪽 | 왼쪽에 짧은 빗금을 더하면 ㅑ·ㅕ·ㅛ·ㅠ |
| ㅣ 오른쪽 빗금 | ㅡ 가로획 | ㅐ = ㅏ + ㅣ, ㅔ = ㅓ + ㅣ |
| ㅏ·ㅐ·ㅣ | ㅗ | ㅘ·ㅙ·ㅚ |
| ㅓ·ㅔ·ㅣ | ㅜ | ㅝ·ㅞ·ㅟ |
| ㅣ | ㅡ | ㅢ |

ㅏ를 생략하면 받침과 ‘자음 + ㅏ’, ㅐ와 ㅣ, ㅘ와 ㅗ가 구별되지 않아 짧은 획을 둔다. 숫자는 트롤과 같은 계통으로 설정했다. 둥근 고리 끝을 접고 꼬리의 진행 방향을 바꿨다. 드라코니안 구간의 느낌표·물음표·따옴표 등 기호 47자는 같은 필체로 그린다. @1, @B, @@ 같은 색상 표기는 그대로 둔다.

## 코드와 조판

[변환기](lib/application/scripting/draconian_text.dart)가 [공통 분해기](lib/application/scripting/hangul_script.dart)로 한글을 사용자 정의 영역에 옮긴다. 완성형, 현대 분해형 및 호환 자모를 지원한다. 호환 자모의 복합 모음과 겹받침은 ㅘ, ㄺ처럼 한 자모로 입력한다. 초성과 중성 사이에 색상 태그를 넣지 않는다.

| 시작 코드 | 순서 |
|---|---|
| U+E700 | ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ |
| U+E720 | ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ |
| U+E740 | ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ |
| U+E760 | 0123456789 |
| U+E770–E79E | 변환기의 `_marks`와 pen.py의 ORDER 순서 |

[LoreDraconian.ttf](assets/fonts/LoreDraconian.ttf)의 OpenType GSUB rlig가 초성·중성 399쌍을 먼저 합치고, 받침을 자음으로 바꾼 뒤 앞뒤 문맥에 따라 형태를 고른다. 예를 들어 ‘닭’은 E703 E720 E748로 저장되고 ‘다 + ㄹ + ㄱ’으로 이어진다. 글자를 한 글리프씩 그리면 조합되지 않으므로 한 단어를 함께 조판한다.

160 UPM, 기준선 위 130, 아래 30, 줄 간격 0이다. 16px에서 자음은 16px, 모음의 추가 폭은 0, 숫자와 기호는 8px이다. 가·각·값은 각각 16·32·48px을 차지한다. Flutter에서는 DungGeunMo와 HDConfig.scriptFonts를 함께 쓴다.

## 재생성

제작 원본은 Git 제외 폴더인 `species_scripts_local/draconian/`에 있다. 다른 PC에는 해당 폴더와 상위 cm2.js도 복사한다. vector.py는 pen.py의 중심선을 기울인 타원형 펜촉으로 확장한 뒤 TrueType 이차 곡선으로 바꾼다. 16px 좌표에서 자음 사이의 곡선은 y=10.3, 기울기 −0.15로 만난다. 모든 접점과 모음 분리, HarfBuzz 조합 검사가 통과하면 앱에 TTF를 복사한다.

저장소 루트에서 실행한다. 로컬 의존성이 이미 있으면 첫 줄은 생략한다.

```powershell
python -m pip install --target species_scripts_local/.deps fonttools==4.69.1 skia-pathops==0.9.2 uharfbuzz==0.57.0
python species_scripts_local/draconian/vector.py
dart compile js -O2 species_scripts_local/draconian/browser.dart -o species_scripts_local/draconian/draconian.js
node species_scripts_local/draconian/test.js
Set-Location lore2026_app
flutter test --no-pub test/presentation/orc_font_test.dart test/dev/language_menu_test.dart test/flow/cm2_language_test.dart
```
