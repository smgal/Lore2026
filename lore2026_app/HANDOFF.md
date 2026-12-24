# 인계 문서 — lore2026_app

최신 인계는 2026-12-24 1·2·3부 주인공 자동 생성이다. 아래의 이전 기록은 해당 작업 날짜를 기준으로 한다.

## 1·2·3부 주인공 자동 생성 (2026-12-24)

- 여는 글 뒤, 이름 입력 전에 직접 만들기와 자동으로 만들기를 선택한다. 자동 생성은 이름·성별·계급·능력치를 미리 보여 준다. 확정하거나 재생성하고, 생성 방법 선택으로 돌아갈 수 있다. 재생성할 때는 직전에 나온 이름을 제외한다. 1부는 주인공을 확정한 뒤 동료 넷을 고른다.
- 투사와 메이지 프리셋은 일반 생성과 같은 성격 질문 답안, 성별 보너스, 계급 조건을 사용한다. 둘 다 1레벨에 HP 110으로 시작하며 민첩성·정확성·행운에 40점, 기술치에 60점을 배분한다. 투사는 여섯 기술을 고르게 배분하고 메이지는 기본 공격 마법과 치료를 갖춘다. 한국어와 네 정식 번역에 선택 문구를 추가했다.

## 1부 대사의 고유명사 표기 (2026-12-24)

- 한국어로 표시되는 1부 CM2 원문에도 기존 NPC·전투·장소의 한글 표기를 적용했다. 로드안이 첫 알현에서 상대를 처음 언급할 때 한국어는 `네크로만서`, 영어는 `Nexomancer`로 표시한다. 푯말·예언·엔딩에서도 같은 이름을 쓴다. 한글 원문과 기존 번역은 리소스 ID로 다시 연결했고, 다른 편과 원문이 같아진 문장은 기존 항목을 공유한다.
- 영어·일본어·중국어 간체·번체의 1부 대사를 기존 NPC 이름, 전투명, 장소 표시명에 맞췄다. 늪의 관문 예언서와 소문에는 이명 `Ancient Evil`을 쓰고, 자기소개에는 프로필의 전체 호칭 `Malveil, the Ancient Evil`을 쓴다.
- 블랙 나이트는 `hasDialogue: false`인 이름 프로필로 등록했다. 엔딩에서 블랙 나이트·아키몽크·아키메이지의 이름을 `NPC::GetName`으로 조회한다. 세 엔딩 문장의 리소스 ID는 유지했고 블랙 나이트의 전투 표기와 프로필 이름은 같은 번역을 사용한다.
- 앱 전체 테스트 390개와 정식 번역 네 언어의 4,356개 리소스 검증을 통과했다. CM2 대본 179개는 오류 0건과 기존 `JOINED_POLLUX` 경고 1건이며, 앱 정적 분석은 오류·경고 0건이다.

## NPC 이명과 전체 호칭 (2026-12-24)

- NPC 프로필의 `epithet`, `fullName`은 선택 필드다. `NPC::GetName()`은 현재 NPC의 이름을, `NPC::GetName("epithet")` 또는 `NPC::GetName("fullName")`은 지정 호칭을 반환한다. 다른 NPC는 `NPC::GetName("ID", "fullName")`과 같이 조회한다. 누락·빈 필드는 현재 언어의 이름으로 폴백하며, 이름을 알게 되는 사건은 기존 `NPC::LearnName`으로 처리한다.
- 선택 필드는 별도의 리소스 ID를 갖는다. 한국어가 같아도 영어 이름과 이명을 다르게 지정할 수 있도록 용어집의 정확한 리소스 ID 기준을 원문 기준보다 우선한다. 선택 필드는 일반 원문 검색 후보에서 제외한다.
- 영어에서 네크로만서는 Nexomancer, 강령술사 직업은 Necromancer로 표기한다. 주요 인물의 영어 이름은 Malveil, Lorewarden, Kie, Astramire, Cruxblade, Hellstalker이며, Kie의 전체 호칭은 Kie the Prodigy다. 1부 최종전의 아키메이지와 아키몽크는 원작 철자인 ArchiMage / ArchiMonk를 사용하며 독립 대화가 없는 이름 프로필로 등록한다(`hasDialogue: false`). Malveil과 Cruxblade의 자기소개는 프로필의 전체 호칭을 사용한다.
- 앱 전체 테스트 387개 통과, 정식 번역 네 언어의 4,362개 리소스 검증 통과, CM2 대본 179개 오류 0건(기존 `JOINED_POLLUX` 경고 1건), 앱 정적 분석 오류·경고 0건이다. 실제 Malveil의 소개와 화자명 공개, 언어별 호칭 조회, 로드안 및 최종전 인물의 이름 폴백을 검증했다.

## 염동력 실기 완료 및 천리안 관찰 범위 조정 (2026-12-23)

- [#7 염동력](https://github.com/smgal/Lore2026/issues/7)은 사용자가 실기 테스트를 완료하여 종료한다.
- [#5 천리안](https://github.com/smgal/Lore2026/issues/5)은 관찰 반경에서 화면 반경을 뺀 만큼만 카메라를 이동하도록 수정했다. 9×9 화면의 반경은 4칸이며 숙련도 60은 최대 2칸, 100은 최대 10칸 움직인다. 맵 경계에서는 관찰 가능한 타일을 최대한 보여 주고 반경 바깥의 지형은 클립한다. 관찰 영역 바깥을 별도로 검은 타일로 그리던 처리를 제거했다. 사용자가 수정 후 실기 테스트를 완료하고 문제가 없음을 확인하여 종료한다.
- 관련 흐름·렌더링 테스트 25개와 앱 전체 테스트 386개 통과. 화면 반경 5칸과 관찰 반경 7칸의 이동 한계, 9×9 화면의 끝까지 지형이 채워지는지와 맵 모서리·작은 맵을 검증했다. 카탈로그 검사 통과, 앱 정적 분석 오류·경고 0건이다.

## 다국어 기능 구현 완료 (2026-12-23)

[#9](https://github.com/smgal/Lore2026/issues/9)와 [#12](https://github.com/smgal/Lore2026/issues/12)는 현재 시나리오의 다국어 지원과 1차 번역 감수, 기술적 검증을 완료하여 종료한다. 한국어·영어·일본어·중국어 간체·번체와 네 종족 문자 모드를 지원한다. 최신 main에서 네 외국어 카탈로그의 각 4,336개 ID 검사를 통과했고 앱 전체 테스트 383개도 재실행해 통과했다.

사용자 결정에 따라 1·2·3부의 모든 시나리오와 게임 시스템이 완성된 후 별도 작업으로 번역 최종 감수와 각 언어의 완주 검증을 진행한다. 그때 확정된 원문과 번역의 의미·문체, 고유명사·용어의 일관성, 실제 플레이 중의 표시를 검토한다. 그전까지 원문 변경과 신규 리소스의 번역은 아래 카탈로그 갱신 절차에 따라 반영한다.

## CM2 다국어 대사 치환과 카탈로그 검증 (2026-12-23)

[#13](https://github.com/smgal/Lore2026/issues/13)을 구현했다. `LoreCellar`, `Clue`, `Underworld2`, `TrolTown`, `DracTown`의 출력용 `JoinString` 6개 문장을 기존 `{$변수}` 및 `{$변수:조사}` 표기로 옮겼다. 각 문장의 기존 ID와 네 번역의 어순을 보존했다. `Clue`의 일본어 감수 문장에는 빠져 있던 주격조사 `が`를 보충했다. 이름이 필요한 분기에서는 `Player::GetName(who)`의 값을 변수에 저장하고 자리 번호는 기존 사건·전투 상태에 사용한다. `Kobold.cm2`의 숫자 계산과 기존 `JoinString` 실행 경로는 유지한다.

- 생성기는 출력용 `JoinString`을 재귀적으로 하나의 템플릿으로 모으며 구성 문자열을 다시 등록하지 않는다. Dart에서는 조사 함수 및 해당 래퍼의 조사 인자와 `HDNoun`, `josa.dart`의 문법용 문자열을 문맥에 따라 제외한다. 별도의 대사·선택지·화자명과 변수에 저장하는 문장은 계속 수집한다.
- `cm2_script`에서 제공하는 슬롯 및 종족 태그 정규식을 생성기와 실행기가 함께 사용한다. 카탈로그 검사는 인자·태그의 일치와 종족 태그 내부의 인자 보존을 검사한다. CM2에 저장된 사용자 이름의 식별 정보를 언어별 출력 캡처에도 유지하고 한국어 조사 판정에는 실제 이름을 사용한다.
- 다섯 카탈로그에서 불필요한 조각·조사 ID 28개를 제거했다. 언어별 4,336개 ID이며 빈 번역 21개 문제는 해소됐다. `fe04551`의 감수 카탈로그를 한국어 원문별로 대조한 결과 같은 원문에 대한 감수본은 언어별로 일치했다. 따라서 살아 있는 불일치 232건의 용어집 값을 감수 카탈로그에 맞췄고, 나머지 2건은 제거한 조사 리소스에 속했다. 예를 들어 `위저드 드라콘`의 영어 표기는 감수본의 `Wizard Draco`로 통일한다.

### 기존 대사 수정과 번역 이관

1. CM2 본문은 [이름·조사 치환 문법](CM2_GUIDE.md#이름과-조사-넣기)으로 작성한다. 기존 문장을 수정할 때는 먼저 한국어 카탈로그에서 ID와 이전 원문을 확인한다. 같은 ID에 새 한국어 원문을 기록하고 네 외국어 카탈로그의 대응 인자 및 종족 태그를 갱신한다.
2. 해당 원문이 `tools/lore_translation_terms.json`에도 있으면 새 원문과 번역을 함께 반영한다. 감수 완료 문장과 용어가 서로 어긋날 때는 원문별로 비교해 한쪽 기준을 채택한다. 초안 도구의 기존 번역 덮어쓰기를 고려한다.
3. 저장소 루트에서 `dart --packages=packages/lore_world_text/.dart_tool/package_config.json tools/lore_language_catalog.dart`를 실행한다. 제거된 ID는 네 번역 파일에서도 삭제하고 신규 ID는 번역을 채운 뒤 같은 명령에 `--check`를 붙여 검증한다. 재생성을 반복해 추가 차이가 없어야 한다.

### 검증

- 네 번역 카탈로그의 ID·빈 항목·용어집·인자·태그 검사를 통과했다. 한국어 카탈로그 재생성을 두 번 실행해 SHA-256 값이 모두 동일함을 확인했다. 별도 임시 사본에서 `Clue`의 실제 영어 문장을 비우거나 치환 인자를 제거하면 검사 종료 코드가 각각 1이 되는 것을 확인했다.
- 앱 전체 테스트 383개 통과. 이슈 지정 시험과 새 `cm2_catalog_dialogue_test.dart`의 43개 시험도 통과했다. 봉인 개수, 석판 발견, 독화살 즉사 분기(전투 승리 이후 실제 대본), 트롤 주민 처형, 드라콘 묘지 선택에서 한국어와 외국어 출력, 받침 유무, 사용자 입력 이름, 번역된 동료 이름, 진행 플래그 및 선택 결과를 확인했다. 네 종족의 글·말 습득 전후 출력도 네 정식 번역 언어에서 검증했다.
- `lore_world_text` 30개, `cm2_script` 50개, `lore_battle_text` 38개 시험 통과. CM2 대본 179개에서 오류 0건, 기존 `JOINED_POLLUX` 경고 1건이다. 앱 정적 분석 오류·경고 0건, 변경한 두 패키지 정적 분석 문제 0건이다.

## 런타임 표시 언어 전환 (2026-12-23)

[#10](https://github.com/smgal/Lore2026/issues/10)의 실제 플레이 언어 변경은 타이틀과 필드 주 메뉴(`Esc`/`Space`)의 `Language:` 항목을 사용한다. 기존 다섯 명령 뒤에 여섯 번째 항목을 추가하고 두 메뉴의 언어 선택 흐름을 공통화했다. `F8`(정순) 및 `Shift+F8`(역순)은 개발자 모드의 언어 감수 전용이다. 타이틀·필드·대화·선택창·전투의 입력 대기 앞에서 처리한다. 일반 모드의 F8은 언어와 대기 상태를 바꾸지 않는다. 선택한 언어는 기존 환경설정에 저장한다.

- CM2 출력 시 `HDLocalizedMessage`에 공식 언어의 문장·인자 치환 결과를 함께 저장한다. 화자명, 사용자 이름, 종족 글·말 습득 상태, 숫자와 조사 등 문장이 작성된 때의 값을 사용한다. 출력 명령과 사건을 재실행하지 않으며 기존 `JoinString`의 비표시 계산과 임의 표현식은 한 번만 평가한다.
- 콘솔은 줄마다 원문 메시지와 기존 줄 범위를 보관한다. 전환 시 같은 메시지의 보이는 범위를 새 언어로 다시 줄바꿈한다. 길어진 대사는 스크롤할 수 있다. CM2 선택지, 머리글, 도착 대사, 오프닝, 편지와 일반 창의 정적 문구도 전환할 수 있다. 종족 문자 모드는 한국어 리소스를 다시 사용한다.
- 일반 Dart 코드에서 이미 조립한 동적 전투·시스템 문장 중 원형을 보존하지 않은 결과에는 다음 출력부터 새 언어가 적용될 수 있다. 실제 플레이 중 언어 변경은 필드 주 메뉴에서 이루어지므로 전투 도중 이미 출력된 동적 문장의 즉시 재번역은 #10의 완료 조건에서 제외한다. 정적 문구는 기존 고유 리소스 ID를 사용한다.
- 좌하단 `진행 기록`·`기록 없음`처럼 `const HDText`로 작성한 고정 문구가 런타임 전환 후에도 직전 언어로 남는 현상을 수정했다. `HDText`가 설정 변경을 직접 구독하므로 부모가 같은 위젯 인스턴스를 재사용해도 즉시 다시 그린다. 간체 중국어로 처음 열 때와 한국어에서 F8로 영·일·중 간체·번체를 전환할 때의 제목 및 안내를 재현 시험으로 확인했다.
- `test/presentation/runtime_language_test.dart`에서 실제 F8·Shift+F8 입력, 아홉 모드, 긴 대사 재줄바꿈, 선택 커서 및 일행 좌표·금화·진행 플래그·대기 보존을 확인했다. 일반 모드의 F8 무시, 필드 주 메뉴 언어 선택·취소·환경설정 저장과 맵 및 일행 보존도 검증했다. 전체 앱 시험은 372개 통과, 기존 #13의 언어 설정 시험 1개 실패다. 관련 시험 48개가 통과했으며 앱 정적 분석 오류·경고는 0건이다. 카탈로그는 기존 4,364개 ID, 빈 번역 21개·용어집 불일치 234개로 동일하다.

## 반신반인 특성 분리 (2026-12-23)

[#1](https://github.com/smgal/Lore2026/issues/1)의 반신반인 작업을 독립 성장 특성으로 확정했다. `Member.demigodOrigin`은 `TraitOrigin.none/innate/acquired`로 저장한다. 1-54 판저 바이퍼 승리 후 현재 일행의 직업·기술·장비·자원 상태를 보존하며 특성만 부여한다. 레벨당 저항·행운 외 여섯 능력치를 각각 1씩 최대 20까지 올린다. 에스퍼의 성장 효과보다 이 효과를 우선하고 탐험 비용과 전직 제한 등 직업별 자격은 유지한다. 근거는 [원작 LORESUB.PAS:1485~1494](reference/pascal_utf8/LORE_1993_src/LORESUB.PAS#L1485)다.

- 개인 상태에 직업명과 반신반인 특성을 함께 표시하고 기존 반신반인 스프라이트를 재사용한다. 1-55 이후 개발자 장면은 승격 당시 레벨을 기록하여 승격 후 레벨 성장만 적용한다.
- 구형 직업 번호 9 저장은 불러오기를 거절하고 나머지 저장은 기존 로더를 사용한다. 새 저장에는 기존 직업과 특성 유래를 함께 기록한다.
- [최종 설계](docs/esper_field_design.md#반신반인-승격-2026-12-23-확정) 기준으로 전투사·마법사 기술치는 현재의 배열과 직업별 수련 체계를 사용한다. 캐릭터 종족 필드 추가는 별도 기능이다.
- 반신반인 장면·전투 입력·저장 왕복·성장·개인 상태표·다국어 표시 등 관련 앱 테스트 58개 통과. 월드 381개, 전투 238개, 월드 문구 27개, 전투 문구 38개, 전투력 4개 테스트 통과. CM2 검사 179개에서 오류 0건, 기존 `JOINED_POLLUX` 경고 1건이다. 다국어 카탈로그는 언어별 신규 ID 2개를 추가해 4,364개씩이며 기존 [#13](https://github.com/smgal/Lore2026/issues/13)의 빈 번역 21개·용어집 불일치 234개는 동일하다.

## 다국어 3단계 — 영어·일본어·중국어 간체·번체 (2026-12-22)

[#12](https://github.com/smgal/Lore2026/issues/12)에서 한국어 카탈로그와 같은 4,362개 ID의 `language_en.json`, `language_ja.json`, `language_zh-Hans.json`, `language_zh-Hant.json`을 추가했다. 영어를 먼저 생성하고 키·인자·표시 태그 검사와 실제 편별 오프닝 및 로드안 대화 실행을 확인한 후 다른 언어를 생성했다. `HDLanguage.isImplemented`는 한국어와 종족 문자 모드, 그리고 한국어 카탈로그의 전체 키와 비어 있지 않은 번역을 갖춘 정식 언어에 대해 참을 반환한다. `Language:`와 선택 언어 이름은 기존 원문 표시를 사용한다.

- `LoreMessages.format()`은 각 언어의 문장 원형에서 인자 순서를 정한다. 영어 번역에 `{arg0:possessive}`, `{arg0:object}`, `{arg0:count:step:steps}` 같은 표기법을 사용할 수 있다. 각각 소유격·목적격·수에 따른 단복수 단위를 처리한다. 조사만 전달하는 기존 인자는 한국어와 종족 문자 모드에서 기존 값을 유지하고 정식 번역에서는 빈 문자열을 전달한다. 인물·품목 등 등록된 표시 이름은 인자 삽입 전에 조회된다.
- CM2의 종족 언어 태그는 해독 상태에 따라 두 가지 원형을 사용한다. 습득 전에는 저작 한국어의 발음을 기존 종족 문자로 인코딩하고, 습득 후에는 현재 정식 언어의 번역 문장을 표시한다. 종족별 글·말의 습득 플래그와 대본 명령은 기존대로다.
- 일본어·중국어 간체·번체에는 각각 Noto Sans CJK JP/SC/TC Regular (Sans2.004)에서 필요한 글리프를 추린 OTF를 등록했다. `HDLanguageSettings.localizedStyle()`을 화면 표시와 대화 줄 폭 측정에 함께 사용한다. 3부의 개별 타이틀은 번역 언어에서 텍스트 로고로 렌더링하며, 긴 타이틀·상태표·선택지·전투 이름은 한 줄 영역에 맞게 축소한다. 이름 입력은 기존 넓은 글자 4자/ASCII 8자 폭 규칙을 사용하고 입력한 값은 원래 문자열로 저장한다. 글꼴 출처와 OFL은 `assets/fonts/LanguageMenu-OFL.txt`에 있다.
- 영어 고유명사는 원작의 표기를 우선한다. `The Codex of Another Lore`는 [LOREHELP.PAS:161](reference/pascal_utf8/LORE_1993_src/LOREHELP.PAS#L161), `Dark Mage Cyllian Cominus`는 [DARKEND.PAS:229](reference/pascal_utf8/DARK_1994_src/DARKEND.PAS#L229), `Into the Mystic`은 [MYSTTITL.PAS:236](reference/pascal_utf8/MYST_1995_src/MYSTTITL.PAS#L236)의 표기를 기준으로 한다. Gaia Terra와 Valiant Peoples는 [LOREENT.PAS:54](reference/pascal_utf8/LORE_1993_src/LOREENT.PAS#L54)와 [LOREENT.PAS:61](reference/pascal_utf8/LORE_1993_src/LOREENT.PAS#L61) 표기를 따른다. 동료·장비·몬스터 이름과 주요 UI·전투 문장·감수한 대사는 `tools/lore_translation_terms.json`에 기준을 두었다. 일본어·중국어의 고유명사 표기는 원작에 공식 표기를 확인하지 못한 경우 음역 또는 대응되는 별 이름을 사용한 잠정 번역이다.

### 리소스 추가·수정 및 번역 감수

- 플레이어가 직접 지은 이름은 정식 번역 언어에서 카탈로그 조회를 건너뛴다. `memberDisplayName()`과 `LoreMessages.literalName()`을 사용해 상태창, 선택창, CM2 인자, 전투 및 세이브 목록까지 이름의 원문을 보존하고, 표시 직전에 `revealNames()`로 꺼낸다. 개발자 장면의 기본 주인공 이름도 카탈로그에서 제외했다. CJK 폰트의 일부 한글 글리프 때문에 같은 이름의 글꼴이 섞이는 현상은 `HDLanguageSettings.localizedSpans()`에서 한글을 `DungGeunMo`로 지정해 해결했다. 상태창의 계급·성별은 `classGenderName()`에서 조합하고 능력치·계급·기술치 번역은 네 언어의 용어 기준을 감수했다.

1. 저작 원문 또는 안정적인 메시지 ID를 수정한 뒤 이전 단계에서 사용한 `tools/lore_language_catalog.dart`로 한국어 카탈로그를 갱신한다. 맵 표시 이름은 맵 에디터 API로 조회한다.
2. 각 언어 카탈로그의 동일 ID에 번역을 추가하고 인자·색상 태그·종족 문자 태그·줄바꿈·탭·아이콘을 보존한다. 동일 원문의 용어나 감수 문장이 `tools/lore_translation_terms.json`에 있으면 해당 기준도 함께 갱신한다.
3. `tools/lore_translation_draft.py`는 로컬 CTranslate2 M2M100 418M INT8 모델(원 모델 MIT), SentencePiece, OpenCC로 초안을 만들 수 있는 선택적 보조 도구다. 모델과 라이브러리는 앱의 런타임에 포함하지 않는다. 모델 디렉터리를 인자로 주어 `python tools/lore_translation_draft.py <model-dir> en ja zh-Hans zh-Hant`를 실행하면 기존 번역 항목을 보존하면서 누락된 ID와 용어 기준을 반영한다. 번체 초안은 간체를 OpenCC `s2twp`로 변환하고 번체 용어 기준을 적용한다. `--replace`와 `--review-long`은 의도적으로 초안을 다시 생성할 때만 사용한다. 모델의 명확한 이상 문자, 반복, 전투 문장 및 대표 UI 문구를 정리했으나 기계번역된 모든 대사의 의미·문체를 한 문장씩 원작과 대조하는 감수는 남아 있다. 이 작업은 기술적 표시 범위와 자동 검사 통과를 완료 기준으로 검증했다. 2026-12-23에 #12를 종료하기로 했으며 전체 번역 품질 검토는 모든 시나리오와 게임 시스템이 완성된 뒤 별도로 진행한다.
4. `dart --packages=packages/lore_world_text/.dart_tool/package_config.json tools/lore_language_catalog.dart --check`로 네 번역의 ID 누락·추가, 빈 번역, 인자 및 태그 일치, 한국어 잔존, 글자 깨짐, 용어 기준을 검사한다. CI의 기존 카탈로그 검사에서도 네 언어를 검사한다.
5. 새로운 정식 언어를 추가할 때는 `HDLanguage`에 고정 언어 ID와 언어명을 추가하고 `language_<ID>.json`을 같은 구조로 만든다. 필요한 글꼴과 `cjkFont` 또는 언어별 조판 규칙을 등록하고, 카탈로그 검사기의 정식 언어 목록을 확장한다. 기존 언어 선택·저장 복원, 종족 문자 해독, 대화 줄 측정·선택 창을 함께 시험한다.

### 검증

- 4개 번역 카탈로그 모두 4,362/4,362개 ID이며 키·인자·태그·용어 기준 검사 통과. 영어 오프닝 및 로드안 의뢰 1~3부 실행 시험 통과. `lore_world_text` 26개, `lore_battle_text` 38개 테스트 통과. 앱 정적 분석 오류·경고 0건(기존 정보 메시지 47건).
- 앱 전체 테스트 365개 통과. 마지막 표시 간격 조정 뒤 관련 화면 테스트 26개도 재실행하여 통과했다. 정식 번역 네 언어에서 1·2·3부의 실제 오프닝·로드안 의뢰, 네 종족의 습득 전후 문자 표시와 기존 저장·언어 설정 복원을 확인했다. 긴 영어·CJK 대화의 줄 폭, 타이틀·선택창·HUD·전투·이름 입력·오프닝·편지를 800×480에서 검사했다. `build/lore12-screens`에 52개 대표 화면을 캡처했으며 `flutter test --no-pub test/presentation/script_display_mode_test.dart --dart-define=LORE_SCREENSHOTS=<기존 폴더>`로 재현할 수 있다. 일본어·중국어 글꼴의 번역 리소스 내 CJK 글리프 누락은 0개다. 원래 명명법이나 소스 코드 자체가 퍼즐 단서인 영어·프랑스어 표시, 명령어와 프로그래밍 언어 표기는 원문을 보존했다.

## 다국어 2단계 — 한국어 리소스 및 전체 종족 문자 모드 (2026-12-22)

[#11](https://github.com/smgal/Lore2026/issues/11) 작업으로 타이틀에서 오크·트롤·코볼트·드라코니안을 선택하면 기존 TTF와 변환기를 게임의 평문·색상 문장·대화·상태표·선택창·편지·전투·오프닝에 적용한다. 3부 로고는 종족 문자 모드에서 같은 제목의 글자 로고를 그린다. 긴 타이틀과 한 줄 상태·선택 항목은 표시 문자열의 실제 폭에 맞춰 축소한다. `Language:` 메뉴와 9개 언어 선택지는 모두 원문으로 표시한다. 사용자 이름은 입력·저장할 때 그대로 보관하고 한글 이름은 화면에서 선택한 문자로 변환한다. 기존 영문 고유명사와 단축키는 읽을 수 있게 유지한다. 원작의 영문 종료 인사 세 문장은 종족 모드에서 한국어 뜻을 해당 문자로 표시한다.

- `assets/common/language_ko.json`에 한국어 메시지 ID 4,361개가 있다. 1·2·3부 CM2, NPC 이름·미인지 이름, 개발 장면, UI와 두 문장 패키지의 원문을 수집했다. 맵 에디터 OpenAPI로 가져온 70개 지도 표시 이름은 `map.<논리 맵 ID>.title`로 등록했다. NPC는 `npc.ep<N>.<id>.name`과 `.unknownName`, 개발 장면은 `dev.<id>.<field>`를 쓴다.
- 한국어 저작 원문은 CM2, NPC 프로필, 기존 이름표 및 Dart 기본 문구에 두고 카탈로그를 생성한다. 이를 통해 대본을 읽으면서 그대로 수정할 수 있고 자산 누락 때 원문으로 표시할 수 있다. 고정 원문은 `HDLanguageSettings.sourceText()`에서 원문에 해당하는 카탈로그 ID를 찾아 조회하며, 기존 ID는 원문이 이동해도 생성기가 유지한다. 편집 후에도 동일 ID를 유지해야 하는 정적 원문의 경우 카탈로그의 해당 ID에 새 한국어 원문을 반영한 뒤 생성기를 실행한다.
- `LoreMessages.text(id, koreanTemplate, arguments)`는 `packages/lore_world_text/lib/src/message_resources.dart`에 있다. 전투·필드 문장의 동적 인자와 CM2 `JoinString` 표시 표현식은 템플릿을 조회한 후 인자를 삽입한다. `HDLanguageSettings.source()`는 원문 리소스를 조회하고 `displayText()`가 종족 문자를 적용한다. `HDText`와 `HDTextUtils`는 표시 및 폭 측정에 이 경로를 사용한다. CM2의 `{orc:글:...}` 등 종족 언어 습득 조건은 기존 `expandTemplate()`이 처리한다. 이미 인코딩된 글자는 재변환하지 않는다. 색상 태그, 탭으로 나눈 상점 열, 줄·페이지 경계를 보존한다.
- 카탈로그 검사기는 `tools/lore_language_catalog.dart`다. 저장소 루트에서 `dart --packages=packages/lore_world_text/.dart_tool/package_config.json tools/lore_language_catalog.dart`로 갱신하고, 같은 명령 끝에 `--check`를 붙이면 누락·변경된 원문, 아직 ID를 연결하지 않은 동적 한국어 문장, 표시 어댑터를 거치지 않는 `Text` 호출 및 추가 번역의 알 수 없는 ID/인자를 검사한다. 최초에는 `packages/lore_world_text`에서 `dart pub get`을 실행한다. CI에서도 `lore_world_text` 작업에 이 검사를 연결했다. 맵 제목이 바뀌면 MapEditor `GET /api/ai/maps` 응답의 `lore.name`, `lore.title`을 `{name, title}` 배열로 저장하고 `--map-titles=<파일>` 옵션으로 카탈로그를 갱신한다.

### 3단계 영어 작업 진입점

`assets/common/language_en.json`을 `language_ko.json`과 같은 ID/문자열 구조로 만든다. `HDLanguageSettings.loadResources()`가 앱 시작 때 언어 에셋을 읽고 선택한 정식 언어에서 조회한다. 누락된 ID는 한국어 카탈로그와 원문으로 대체한다. `{arg0}` 등 동적 인자는 언어에 맞게 배치하고 `@B`, `@@`, 줄바꿈과 CM2의 `{주인공}`, `{$변수}`, 종족 글·말 태그를 보존한다. 번역 문장에서 이미 한국어 조사가 붙은 인자가 필요한 부분은 이름과 조사를 독립 인자로 나눠 언어별 어순을 적용해야 한다. 여러 이름표나 짧은 문구를 합쳐 표시하는 곳도 영어 번역 단계에서 각각 원본 리소스 ID로 조회하도록 확인한다. 사용자 입력 이름의 번역 정책, 정식 언어별 로고와 글꼴 확대, 번역 완료율 및 장면별 검증을 마친 언어부터 `HDLanguage.isImplemented`를 갱신한다.

### 검증

- 앱 350개 테스트 통과. 신규 시험에서 4개 문자 모드마다 1·2·3부 실제 오프닝 및 로드안 의뢰를 실행하여 보상·플래그·변수와 사용자 이름을 확인했다. 800×480 렌더링에서 타이틀, 상태표, 대사, 전투 목록, 선택창, 편별 오프닝, 편지의 글꼴과 폭을 확인했다. 기존 종족 문자 혼용·중복 변환·색상 태그·개행과 선택 결과도 검사했다. `test/presentation/script_display_mode_test.dart`의 `--dart-define=LORE_SCREENSHOTS=<기존 폴더>`로 대표 화면을 다시 캡처할 수 있다.
- `lore_world_text` 25개, `lore_battle_text` 38개, `cm2_script` 50개 테스트 통과. 세 패키지 정적 분석 결과 문제 0건. `flutter analyze --no-pub --no-fatal-infos` 오류·경고 0건(정보 메시지 47건). CM2 대본 179개에서 오류 0건, 기존 `JOINED_POLLUX` 경고 1건이다. 마지막 타이틀 배치 수정 뒤 관련 테스트 32개와 카탈로그 검사를 다시 통과했다.

## 다국어 1단계 — 타이틀 Language 메뉴 (2026-12-22)

상위 [#9 다국어 지원](https://github.com/smgal/Lore2026/issues/9)의 [#10 타이틀 언어 설정과 공통 기반](https://github.com/smgal/Lore2026/issues/10)을 구현했다. 일반 타이틀의 5번(개발자 모드 6번)에서 중앙 선택 창을 열면 9개 언어·모드를 동시에 표시한다. 숫자·방향키·Enter·클릭·터치로 선택하며 Esc로 취소한다. 현재 언어에 커서가 놓이고 선택하면 `Language: English`처럼 메뉴가 갱신된다. 종족 문자 모드의 선택지에는 한글과 영문 이름을 함께 보여 준다.

- `lib/application/language_settings.dart`의 `HDLanguage`는 고정 ID `ko`, `en`, `ja`, `zh-Hans`, `zh-Hant`, `orc`, `troll`, `kobold`, `draconian`을 사용한다. `isScriptMode`와 `script`로 네 종족 문자 모드를 구분하고 `resourceLanguage`로 한국어 리소스를 지정한다. 현재 전체 표시가 구현된 언어(`isImplemented`)는 한국어다.
- `HDLanguageSettings`는 `ChangeNotifier` 싱글턴이다. `main()`에서 `init()`을 부르고 `SharedPreferences` 키 `lore2026_language`에 선택 ID를 저장한다. 기본값 및 알 수 없는 ID는 `ko`다. `select()`가 성공하면 변경 알림을 발생시킨다. 세이브 형식이나 새 게임·불러오기 과정에 언어 설정을 포함하지 않는다.
- 출력 진입점은 `HDLanguageSettings().text(id, korean, resources: ...)`이다. 선택된 리소스 언어의 ID를 찾고, 누락 시 한국어 리소스와 한국어 원문 순으로 대체한다. 그 결과는 `displayText()`를 거친다. 첫 타이틀 메뉴에 `title.trilogy`, `title.newGame`, `title.continue`, `title.credits`, `title.developer`, `title.cellar` ID를 연결했다. `menuLabel`과 `HDLanguage.choiceLabel`은 모든 모드에서 접근 가능하도록 표시 변환을 거치지 않는다.
- 기존 제목 글꼴과 둥근모에 없는 일본어·중국어 언어명 아홉 글자를 [Noto Sans CJK SC Regular (Sans2.004)](https://github.com/notofonts/noto-cjk/blob/Sans2.004/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf)에서 추려 `LanguageMenuCjk.otf`에 추가했다. `assets/fonts/LanguageMenu-OFL.txt`에 출처와 라이선스를 포함했다. 타이틀과 앱 테마에서 대체 글꼴로 사용한다.
- 앱 전체 테스트 340개 통과, `flutter analyze --no-pub --no-fatal-infos` 오류·경고 0건(기존 정보 메시지 41건). `test/presentation/episode_title_test.dart`에서 9개 선택지의 동시 표시와 키보드·마우스·터치 선택, 취소, 개발자 모드의 순번을 확인했다. `test/flow/language_settings_test.dart`에서 고정 ID, 저장값 복원, 한국어 대체 출력과 알림을 검사했다. `test/flow/title_to_ep2_home_test.dart`에서 새 게임과 기존 형식의 저장·불러오기, `test/flow/save_game_test.dart`에서 저장 거절 시 언어 설정 복원을 확인했다.

### 당시 2단계 작업 진입점

- `HDLanguageSettings.displayText()`는 현재 원문을 반환한다. 이곳에 기존 종족 문자 변환기를 연결하고 색상 태그, 숫자, 동적 인자, 줄·페이지 구분을 보존한다. CM2의 `{orc:글:...}` 등의 세계 내 언어 습득과 전체 게임 표시 모드는 별개이므로, `ScriptLanguage`와 기존 습득 플래그의 의미를 유지한다.
- CM2 대사, NPC 프로필, 표시용 맵 이름, 각 패널, 전투 및 상점·메뉴, 편별 오프닝과 종료 화면 등의 표시 경로를 조사해 안정적인 리소스 ID와 출력 변환을 적용한다. 문자열 폭 재기와 줄바꿈은 변환된 글자 기준으로 맞춘다. 번역 리소스와 언어별 그래픽 조회는 이후 단계에서 확장하고 실제 구현이 완료된 언어의 `isImplemented`를 갱신한다.

## 1·2·3부 주요 NPC 독립 대화 (2026-12-21)

전 편의 맵·편 공통 CM2 및 로드안 시범 대본을 조사해 편별 NPC 프로필과 대본 105개(고유 ID 87개)를 구성했다. 1부 33개, 2부 29개, 3부 43개다. NPC가 이야기에서 직접 발화하거나 문서를 남기는 경우, 개별 의뢰·교육·합류·전투 전후·재회가 있는 경우를 분리했다. 이름이 밝혀지지 않는 주요 역할 인물도 포함한다. 일상적인 시설·주민·경비·상점 대화와 대원의 동적 대사는 기존 맵 CM2에 남긴다. 베라트릭스처럼 언급·묘비만 있고 별도 발화가 없는 인물과 1부 시작 때 선택하는 대원은 기존 인물·일행 자료에서 관리한다.

- 프로필과 대화는 각 편의 `assets/ep<N>/npcs/<id>/profile.json`, `dialog.cm2`에 있으며 `pubspec.yaml`에 등록한다. 맵의 위치·출현·이동·전투 구성·화면 연출은 맵 CM2에서 지정한다. 인물 대화의 조건, 선택, 보상, 합류와 인지 상태는 NPC 대본으로 옮겼다. 맵 타일 갱신은 합류 플래그가 새로 켜졌을 때 실행한다. 전체 편의 의뢰·원정·결말 플래그 및 변수 키는 기존 그대로 사용한다.
- NPC 대본의 `NPC::Say`와 `NPC::ArrivalSay`는 기존 엔진과 `knownNpcIds`를 이용한다. 자기소개, 주민 증언, 푯말, 지니어스 기의 쪽지·보스 소개, 데네브의 의지, 실리안 카미너스의 고대 석판과 파피루스에서 이름을 배운다. 2부 오프닝 및 전편 동료, 3부의 알비레오 편지, 이전 만남을 나타내는 플래그·변수에서 개발자 장면과 기존 저장의 인지 상태를 복원한다. 선택적으로 들은 옛 저장의 대사는 정확한 수신 여부를 복원할 자료가 없으므로 기존 진행에서 확인되는 인물만 복원한다.
- 동일 인물의 ID는 편을 넘어 유지한다. 네크로만서는 3부 카노푸스와 같은 `canopus`를 쓰며, 1부 사칭자는 `false_necromancer`다. 카노푸스의 의지와 알비레오의 의지는 각각 별개의 존재로 두었다. 3부 카미너스와 2부의 후손 실리안 카미너스는 별도다. 근거는 [3부 원작 MYSTTIME.PAS](reference/pascal_utf8/MYST_1995_src/MYSTTIME.PAS#L184), [MYSTTAL2.PAS](reference/pascal_utf8/MYST_1995_src/MYSTTAL2.PAS#L707)이다. 1부 전직 도둑과 2부 머큐리는 황금 방패를 숨긴 과거가 동일하므로 `mercury`로 연결했다([DARKTALK.PAS](reference/pascal_utf8/DARK_1994_src/DARKTALK.PAS#L235)).
- 동일성이 명시되지 않은 경우에는 대본의 이름과 시대·역할을 함께 판단했다. 1·2부 라스트디치 성주는 가까운 시대와 같은 직위에 있어 동일 ID를, 약 100년 앞선 3부의 성주와 가이아 테라 성주·데스 나이트·아키드라코니안의 동명 직위는 별도 ID를 사용한다. Jr. 안타레스는 1부의 기사 영혼과 3부의 위저드가 같은 이름을 사용하므로 동일 ID로 연결했으며 원작에서 두 사람의 동일성을 명시적으로 확인하지는 못했다([LORETALK.PAS](reference/pascal_utf8/LORE_1993_src/LORETALK.PAS#L110), [MYSTTAL2.PAS](reference/pascal_utf8/MYST_1995_src/MYSTTAL2.PAS#L188)). 피라미드의 남자와 창시자, 타임워커의 동일성은 확정할 수 없어 각각 독립 ID로 두었다.
- 검사기가 모든 NPC 디렉터리의 프로필·대본을 읽고 ID, 필수 프로필 필드, 호출 장면 존재·중복, NPC 함수의 사용 맥락을 검사한다. 대본 분리 전후의 표시·선택 문구 2,168개와 플래그·변수 변경, 주요 보상·합류·맵 이동·전투 시작 등 1,637개 명령을 대조했다. 횟수와 문구가 일치하며, 최초 로드안 시범 작업의 자기소개 표기 변경 두 문장만 예외다. 동일 본문을 일반 대사와 도착 대사로 사용하는 곳은 변수로 공유한다.
- 검증 결과는 앱 전체 테스트 336개 통과, CM2 대본 179개 오류 0건과 기존 `JOINED_POLLUX` 경고 1건이다. 스피카 자기소개·구형 이름 목록 저장 복구, 네크로만서 사칭자의 독립 인지, 리겔 치료와 재접촉 조건, Flutter 에셋 등록, 종족 문자 습득 전후 발화 및 도착 후 대사를 확인했다.

### 여러 편에 등장하는 인물

| NPC ID | 이름 | 등장 편 |
| --- | --- | --- |
| `ahn_young_kie` | 안영기 | 1, 2, 3 |
| `albireo` | 알비레오 | 2, 3 |
| `ancient_evil` | 에인션트 이블 | 1, 3 |
| `antares_jr` | Jr. 안타레스 / 안타레스 Jr. | 1, 3 |
| `asmodeus` | 아스모데우스 | 2, 3 |
| `canopus` | 네크로만서 / 카노푸스 | 1, 2, 3 |
| `imprisoned_knight` | 투옥된 기사 | 1, 2 |
| `lastditch_lord_e1` | 라스트디치 성주 | 1, 2 |
| `lord_ahn` | 로드안 | 1, 2, 3 |
| `lore_hunter` | 로어 헌터 | 1, 2 |
| `mad_joe` | 미친 조 | 1, 2 |
| `mephistopheles` | 메피스토펠레스 | 2, 3 |
| `mercury` | 머큐리 | 1, 2 |
| `polaris` | 폴라리스 | 1, 2 |
| `red_antares` | 레드 안타레스 | 1, 2 |

### 각 편에만 등장하는 인물

- **1부**. 알비레오의 의지 (`albireo_will`), 아키드라코니안 (`archdraconian_e1`), 아크투루스의 의지 (`arcturus_will`), 아스트랄 머드 (`astral_mud`), 카노푸스의 의지 (`canopus_will`), 크랩 갓의 왕 (`crab_god_king`), 데스 나이트 (`death_knight_e1`), 데네브의 의지 (`deneb_will`), 드라코니안 (`draconian_scholar`), 네크로만서 (`false_necromancer`), 프로스트 드래곤 (`frost_dragon_e1`), 가이아 테라 성주 (`gaea_lord_e1`), 고르곤 세 자매 (`gorgon_sisters`), 로어 헌터의 아내 (`lore_hunter_wife`), 판저 바이퍼 (`panzer_viper`), 피라미드의 남자 (`pyramid_man`), 리겔 (`rigel`), 시리우스의 의지 (`sirius_will`), 스켈레톤 (`skeleton`), 스피카 (`spica`), 워터 필드 국왕 (`waterfield_king`).
- **2부**. 베리알 (`belial`), 베텔규스 (`betelgeuse`), 실리안 카미너스 (`cyllian_caminus`), 죽음의 기사 (`death_knight_e2`), 악마 사냥꾼 (`devil_hunter`), 생존자 (`dome_survivor`), 지니어스 기 (`genius_kie`), 가디안 레프트 (`guardian_left`), 가디안 라이트 (`guardian_right`), 헤라클레스 (`hercules`), 기계 생명체 (`mechanical_lifeforms`), 머린 (`merlin`), 몰록 (`moloch`), 레굴루스 (`regulus`), 남십자성의 전사 (`southern_cross_warrior`), 타이탄 (`titan`).
- **3부**. 알코르 (`alcor`), 알골 (`algol`), 알타이르 (`altair`), 아키드라코니안 (`archdraconian_e3`), 베크룩스 (`becrux`), 카미너스 (`caminus`), 카노푸스의 어머니 (`canopus_mother`), 카펠라 (`capella`), 데네볼라 (`denebola`), 드라콘 수호령 (`draco_guardian_spirit`), 인간 포로 (`draco_human_prisoner`), 드라코니안 수감자 (`draco_prisoner`), 대예언자 (`draco_prophet`), 17대 드라콘제왕 (`draconian_emperor_17`), 드라코니안킹 (`draconian_king`), 아인슈타인 (`einstein`), 가이아 테라 성주 (`gaea_lord_e3`), 금빛 인어 (`golden_mermaid`), 은둔자 (`hermit_draco`), 은둔자 (`hermit_kobold`), 코볼트킹 (`kobold_king`), 해골 (`kobold_skull`), 라스트디치 성주 (`lastditch_lord_e3`), 광산 감독 (`mine_supervisor`), 미자르 (`mizar`), 오크킹 (`orc_king`), 폴록스 (`pollux`), 프록시마 (`proxima`), 쇠돌이 (`soedori`), 신전의 현자 (`temple_sage`), 트롤킹 (`troll_king`), 트롤 물리학자 (`troll_physicist`), 배리언트 피플즈 성주 (`valiant_lord`), 베가 (`vega`), 베스퍼 생존자 (`vesper_survivor`).


## 탐험 초능력 통합 검증 (2026-12-21)

main `885f611`을 기준으로 [통합 브랜치](https://github.com/smgal/Lore2026/tree/work/field-esp-integration)에 공통 규칙, [#5 천리안](https://github.com/smgal/Lore2026/issues/5), [#6 독심](https://github.com/smgal/Lore2026/issues/6)의 변경을 통합했다. 작업 경로는 `.worktrees/field-esp-integration`이다. 여섯 능력의 습득·비용 판정을 하나로 맞추고 천리안과 염동력의 렌더링 변경을 함께 적용했다. [세부 설계](docs/esper_field_design.md)를 참고한다.

원래 작업 경로 `field-esp-common`, `issue-5-far-sight`, `issue-6-mind-reading`의 미커밋 변경은 통합본에 포함됐다. 후속 구현과 테스트는 통합 브랜치를 기준으로 진행한다. main과 현재 Pages 배포의 기준은 `885f611`이다. 천리안과 독심 개편을 Pages에서 확인하려면 사용자의 main 병합 요청에 따라 통합본을 배포한다.

- 예언은 주인공 숙련도 0부터 무료다. 에스퍼의 양방향 전직 제한을 적용했다.
- 천리안은 숙련도 60부터 반경 6칸을 관찰하고 숙련도 100에 14칸까지 넓어진다. 관찰은 일행의 좌표·시간·효과 잔량을 보존하며 확인·Esc·닫기로 끝난다.
- 독심은 탐험 숙련도 40부터 비용 계수 3으로 사용한다. 1-35 스피카 교육·독심·잠재력·숙련도 조건과 제의 취소, 레굴루스와 드라콘 언어 습득을 검사했다.
- 3-49에서는 두 계열의 단독 주인공 숙련도 19·20과 초감각 만료 후 목적지 크리스탈 사용을 확인한다. 2·3부 예언 테스트도 실제 무료 시전을 거쳐 대본을 실행하도록 변경했다.

통합 회귀 테스트 총 1,050개 통과(앱 317, 월드 379, 전투 237, 월드 문구 25, 전투 문구 38, 전투력 4, CM2 50). 앱 정적 분석은 정보 메시지 41건, 오류·경고 0건으로 통과했다. CM2 검사기는 대본 74개, 오류 0건, 기존 `JOINED_POLLUX` 경고 1건이다.

### 다음 세션의 확인 순서

개발자 모드는 웹 주소에 `?dev=1`을 붙여 켠다. 장면을 연 후 필드에서 Tab을 눌러 개인의 탐험 초능력 숙련도와 HP·MP를 설정하고 무작위 조우를 끌 수 있다. 좌표는 CM2 기준(1부터)이다.

| 상태 | 확인 대상 | 재현 절차 및 완료 기준 |
| --- | --- | --- |
| [x] 사용자 실기 | [#7 염동력](https://github.com/smgal/Lore2026/issues/7) | 2026-12-23 사용자 실기 완료. |
| [x] 사용자 실기 | [#5 천리안](https://github.com/smgal/Lore2026/issues/5) | 2026-12-23 카메라 이동 한계 조정 후 사용자 실기 완료. |
| [ ] 실제 길 찾기 | [#3 초감각](https://github.com/smgal/Lore2026/issues/3) / [#1](https://github.com/smgal/Lore2026/issues/1) | 3-49 하데스 테라 (31,21)에서 숙련도 19에는 사용 불가, 20에는 20걸음의 효과가 생긴다. 위장 통로 표시를 따라 실제로 (46,48)에 걸어간다. 필요하면 재시전하고, 효과를 만료시킨 후 크로매틱 크리스탈로 빛의 지붕에 진입한다. 목적지에서 시전 여부와 무관한 진입은 자동 테스트 완료 상태다. |
| [x] 자동 검증 | [#6 독심](https://github.com/smgal/Lore2026/issues/6) | 1-35 스피카·2-44 레굴루스·3-31 은둔자 대화, 숙련도 39·40, 기존 저장과 비용 분담까지 통과했다. |
| [x] 구현 | 반신반인 특성 | 2026-12-23 독립 성장 특성으로 구현했다. [최종 설계](docs/esper_field_design.md#반신반인-승격-2026-12-23-확정) 참고. |

구형 직업 9 세이브에는 승격 전 직업이 없으므로 불러오기를 거절한다. 새 저장은 기존 직업과 특성 유래를 함께 보존한다.

#1은 GitHub에서 열린 상태다. #6은 자동 검증을 완료해 종료했고 #5와 #7은 사용자 실기를 완료해 종료한다. 3-49 하데스 테라에서 초감각을 이용한 실제 길 찾기와 초감각·투시 지속 걸음 및 수련 비용 검토가 남았다.

### 자동 회귀 테스트 재실행

통합 worktree의 `lore2026_app` 디렉터리에서 실행한다.

```powershell
flutter pub get --offline
flutter test --no-pub
flutter test --no-pub test/flow/sight_powers_test.dart test/flow/far_sight_test.dart test/flow/mind_reading_test.dart test/flow/telekinesis_test.dart test/flow/lore_cellar_test.dart test/presentation/panels/ability_menu_test.dart test/presentation/panels/wall_visibility_test.dart
flutter analyze --no-pub --no-fatal-infos
```

패키지별 전체 테스트는 `packages/lore_world`, `lore_world_text`, `lore_battle`, `lore_battle_text`, `lore_battle_power`, `cm2_script`에서 `dart pub get --offline` 후 `dart test`로 실행한다. `tools/lore_cm2_check`에서 `dart run bin/check.dart --assets ../../lore2026_app/assets`로 대본을 검증한다.

## 전투 시뮬레이터와 전투력 검증 (2026-12-19)

[전투력 보정 및 본 게임 적용 v9](../tools/battleSimulator/ASSESSMENT_V9.md) 완료(2026-12-20). v8 통제 결과로 산식을 보정하고 새 필드 편성 301,320회를 실행했다. 우세 이상 자동 허용의 기본 완주 승률은 1~5인 적 99.79%, 6~8인 적 99.51%다. 본 게임은 추정 승률 25·75·99% 경계로 등급을 결정하며 압도적 우세와 기존 레벨 조건을 함께 충족하면 아군 우선권을 얻는다. 게임 선택 상황에서 HP 중단 0·25·50·75%를 선택한다. 이벤트 전투·보상·50라운드 복귀는 기존 방식으로 처리한다.

[전력비 경계 통제 및 독립 재검증 v8](../tools/battleSimulator/BOUNDARY_V8.md)에서 589,760회 평가했다. 당시 권장 등급 경계는 0.75·1.1·1.75배이며 3전사의 우세 시작점은 1.2배 대안을 제안했다. 독립 주 표본에서 1.75배 이상 99.68%였으나 요정·바실리스크처럼 고전력에서도 패배가 반복되는 편성을 확인했다. 본 게임 적용은 v9에서 완료했다.

[전력비와 완주 승패 경계 v7](../tools/battleSimulator/BOUNDARY_V7.md)에서 122,720회 평가했다. 당시 잠정 등급 경계는 0.65·1·1.5배였으며 같은 편성의 HP·적 수·선공을 통제한 후속 검증은 v8에서 완료했다.

[본 게임 수정 인계와 새 대화 시작문](../tools/battleSimulator/START.md)에서 이어 간다. 독립 시뮬레이터와 [고정 검증표](../tools/battleSimulator/VALIDATION.md), [전투력 가설 비교](../tools/battleSimulator/POWER.md)를 완성했다. 6,515개 조건을 시드 20개와 정책 2개로 검증했다. 물리 저항 100 이상인 적이 나온 시드는 원본에 남기고 전투력 평가에서 제외했다.

본 게임은 50라운드를 마쳐도 전투가 계속되면 51라운드부터 직접 지휘한다. 개발자 모드의 무작위 조우 메뉴에 v9 판정, 추정 승률 및 [자동 전투력 개인합](../packages/lore_battle_power/lib/lore_battle_power.dart)을 함께 표시한다. T00017 시드 3에서 소환 예외와 수동 복귀, T05225 시드 1에서 개전 예외와 판정 보류를 [앱 테스트](test/battle/encounter_test.dart)로 확인했다.

[필드 독립 검증 v2](../tools/battleSimulator/FIELD_V2.md)에서 개전 면역과 사전 도주를 제외한 기본 조건의 자동 승리율은 현행 83.24%, 3배 후보 95.76%였다. 정규 대원 HP 60%·적 선공에서는 3배 후보도 43.58%였다. [2-24 요정전](test/battle/field_power_test.dart)에서 전력비 3.52배여도 2라운드에 부상하는 사례를 재현했다.

[첫 공격과 개인별 HP 여유 검증 v3](../tools/battleSimulator/RISK_V3.md)에서 27개 장면을 106,000회 평가했다. 전원 HP 60%인 주 표본에서 보완안은 3배 기준의 승리 중 40.73%만 유지해 채택을 보류했다.

[승리 정산 순서 검증 v4](../tools/battleSimulator/SETTLEMENT_V4.md)에서 2,340승을 재생하고 212,000회를 새로 평가했다. 전원 60%에서 수정안은 승리율 98.61%, 승리 유지율 54.53%를 기록했다. [앱 테스트](test/battle/field_power_test.dart)에서 R00001의 같은 라운드 부상과 승리를 확인했다.

[선공별 적용 검증 v5](../tools/battleSimulator/OPENING_V5.md)에서 212,000회를 새로 평가했다. 적 선공에 v3를 유지한 안은 전원 60% 전체에서 자동 승리율 98.81%, 승리 유지율 54.66%였다. 같은 HP 조건의 적 선공에서는 124건 중 115승·9중단이었다.

[완주 승패 재측정 v6](../tools/battleSimulator/OUTCOME_V6.md)부터 열세·우세는 HP 중단 없이 끝까지 싸운 승패로 평가한다. HP 50% 중단은 변경 가능한 UX 조건으로 보조 지표만 기록한다. v5의 위 9건은 계속 싸우면 모두 승리했다. 물리 면역을 제외하면 3배 이상 158,692승·0패, 2배 이상 3배 미만 23,797승·8패였다. 본 게임의 허용 규칙은 유지했다.

## 필드 개발자 페이지 (2026-12-19)

개발자 모드에서 이동과 대화가 끝난 뒤 Tab을 누른다. Tab·Esc·닫기로 복귀한다. 제목 화면의 개발자 메뉴는 유지하고 필드 주 메뉴에서는 개발 항목을 뺐다. 상단에서 위치와 시각을 확인하고 무작위 조우를 끈다. 테스트 위치는 편 → 장 → 장면 순으로 고른다. 장면을 불러오면 저장하지 않은 진행을 교체한다.

일행 전체와 개인 상태에서 레벨을 올리면 기존 장면 생성 규칙에 따라 회복과 기술치 조정이 함께 적용된다. 일부 마법사는 8레벨부터 대마법사로 전직한다. 진행 탭에서 현재 편의 장면 자료와 세션에 있는 이름을 검색하거나 직접 추가할 수 있다. 이름 아래의 설명은 `lib/application/dev/progress_descriptions.dart`에 있다. 플래그를 바꿔도 맵 입장 스크립트를 다시 실행하지 않는다. 시간·시야 탭은 달력 값을 직접 바꾸므로 경과 시간에 따른 사건을 재현하는 용도와 구분한다.

## 드라코니안 문자 (2026-12-19)

[드라코니안 문자와 재생성](DRACONIAN.md)에 연결형 자음과 모음 가획, 코드표를 기록했다. 개발 메뉴의 글·말 예문과 CM2 변환기를 연결했다. 본편 대사는 유지했다. 로컬 시안은 species_scripts_local/draconian/index.html에서 확인한다.

## 트롤 문자 (2026-12-19)

[트롤 문자와 본편 적용](TROLL.md)에 RTL 조판과 재현 절차를 기록했다. 게임과 로컬 변환기 모두 곡선형 Lore Troll Curve를 쓴다. 트롤 마을과 베스퍼성의 발화 15곳, 비문 1곳과 개발 메뉴의 글·말 예문에 적용했다. 재생성은 로컬 troll 폴더에서 `python vector.py`로 한다. 16px Flutter 출력과 콘솔 줄 폭, 주민의 습득 전후 대사를 테스트했다. 도안과 시안은 로컬 전용 species_scripts_local/troll에 있다.

## 코볼트 문자 (2026-12-19)

[제작 규칙과 본편 적용](KOBOLD.md)에 코드표, 합자와 자폭, 재생성 방법을 기록했다. 3부 코볼트성 용암 푯말 두 문구와 수비대·왕의 발화 여덟 곳이 글·말 습득에 따라 바뀐다. 원작 퀴즈와 전투 조건은 유지했다. 글꼴 원본과 미리보기는 로컬 전용 species_scripts_local/kobold에 있다.

## 조우와 자동 전투 기획 (2026-12-20)

[조우와 자동 전투](docs/encounter_design.md)에 적용한 등급별 선택과 중단 조건을 정리했다. v9 완주 승률 판정을 적용한다. 압도적 우세와 레벨 조건에서 적이 도주에 실패하면 첫 라운드는 아군만 행동한다. 정규 일행 한 명이라도 설정한 현재 HP 기준 이하 또는 행동 불능이면 조우 메뉴의 연속 자동 전투 항목을 숨긴다. 사전 도주는 적 평균 민첩성 × 3%(5~90%)로 한 번 판정하며 잔류 종족이 섞이면 모두 남는다. 연속 자동 전투에서 Enter는 다음 라운드, ↑↓는 기록, Esc는 수동 전환이다. 당시 앱 전체 300개 테스트와 웹 릴리스 빌드가 통과했다. 2026-12-21에 전투 화면의 주인공 첫 명령인 「자동 전투 (이번 턴)」을 복구하고 도망 명령을 동료에게 배정했다.

## 전투 후속 검토 (2026-12-06)

- [ ] **도적 전용 클래스**. 현재 로어에는 도적의 은신·잠입 체계가 없다. 별도 클래스에 은신 상태로 한 걸음 다가간 뒤 다음 턴에 기습하는 능력을 배정할지 검토한다. 기존 암살자와의 역할 차이도 함께 살펴본다.
- [ ] **의식불명인 적을 공격하는 규칙**. 마지막 적이 쓰러졌을 때의 승리 조건, 마무리 시 일행 전체가 받는 경험치, 자동 표적 선택을 함께 본다. 적 하나를 살려 두고 나머지를 마무리하는 편이 유리한지 실제 전투에서 확인한다.
- [ ] **개체 배율과 무작위 조우 난도**. 기존 적 레벨과 보상식을 기준으로, 별도의 배율을 HP·SP에 적용하는 안을 검토한다. 필드별 범위와 일행 레벨 보정, 고정전의 대본 지정값은 밸런스 검증에서 정한다.
- [ ] **오크킹의 참전 타이밍**. 현재 오크킹은 거리 2에서 시작해 근접 행동을 선택하면 접근한다. 앞의 호위가 쓰러질 때까지 기다리는 연출을 검토한다.

- [ ] **적 SP와 전투 난도**. 초자연 능력 전용 적의 회복량, 순수 시전자가 소진 후 고비용 주문을 위해 SP를 모을지, 거리 2의 시전자가 여럿인 적 선공 전투의 초반 피해량을 함께 검증한다.

개발자 모드 **3-13 오크킹 앞**에서 북쪽으로 한 걸음 가면 거리 배치를 확인할 수 있다. 전투 시작 시 전사 둘과 아키몽크는 거리 1, 매직유저 둘과 오크킹은 거리 2다. 적 선공이 끝나면 접근한 적의 거리가 달라질 수 있다. 오크매직유저의 SP 소진·재시전과 방패 밀쳐내기는 이 장면에서, 도주·항복·자비 정산은 필드 무작위 조우에서 확인한다. [전투 규격](../packages/lore_battle/CONTRACT.md)

## 필드·마법 기획 검토 (2026-12-16)

- [x] **[탐험 초능력 설계 확정](docs/esper_field_design.md)**. [#1](https://github.com/smgal/Lore2026/issues/1)의 직업 공통 잠재력, 경험치 수련, 정신력별 비용, 에스퍼 전직 제한, 반신반인 특성 분리와 염동력 조작을 정했다. [#2 예언 안내 수정](https://github.com/smgal/Lore2026/pull/8)은 병합됐다.
- [x] **[#3 초감각](https://github.com/smgal/Lore2026/issues/3) 및 [#4 투시](https://github.com/smgal/Lore2026/issues/4)**. 지속 걸음과 저장, 벽 가림 및 초감각·투시의 조합을 구현했다. 후속 검증은 문서 상단의 탐험 초능력 통합 인계를 따른다. 반신반인 특성 분리는 2026-12-23 완료했다. 전투 초능력은 탐험 개편 후에 논의한다.

- [x] **[공중 부상(Levitate)과 지형 통과 규칙 확정](docs/levitate_design.md)**. 평지에서는 평소처럼 걷고 깊은 낙차에서만 작동하는 추락 방지장으로 정의했다. 늪·용암 피해 경감은 두지 않고 바닥 발판·함정과 `비행 부츠`도 현행을 유지하며, `공중 부상` 중 물 진입 시 안내 문구를 출력한다. 검증용 임시 샘플 맵 `E1_LoreCellar`(로어성 서쪽 `42,26` 계단)를 추가했다.

## 콘솔 감수 (2026-12-18)

- [x] **제1부 로드안의 NPC 독립 대화 시범 적용 (2026-12-21)**. [NPC 대화 규격](CM2_GUIDE.md#주요-npc의-독립-대화). `assets/ep1/npcs/lord_ahn/profile.json`과 `dialog.cm2`에 인물 정보와 로어성·스왐프 게이트·라바 게이트의 대화를 모았다. 각 편은 자체 NPC 프로필과 대본을 보유한다. 맵 CM2는 위치와 장면만 지정하고, 세이브에는 `knownNpcIds`를 기록한다. 로어성 첫 대사는 `성의 군주: 나는 로드안이오.`에서 이름을 기억하고 확인 키를 누르며, 푯말이나 주민에게 이름을 먼저 알았다면 처음부터 로드안으로 표시한다. 기존 저장 및 개발자 장면은 `LORD_STAGE` 등의 진행 상태로 복원한다.
- [x] **로드안 2·3부 확대**. 각 편의 `assets/ep<N>/npcs/lord_ahn/`에 프로필과 대본을 둔다. 2부 로어성 알현·은행 사건, 3부 재판·사면·알현·배신·게이트 음성·코볼트성 봉인·795년 결전의 대사를 연결했다. 2부 주인공은 처음부터 이름을 알고 3부 재판의 서술에서 이름을 배운다. 지도상의 등장 위치와 연출은 각 맵 CM2가 맡는다.
- [x] **다른 주요 NPC의 독립 대화 확대**. 적용 인물과 편별 ID, 인지 경로는 문서 상단의 최신 인계를 참고한다.
- [키 대기와 이동 재개 규격](CM2_GUIDE.md#pressanykey와-이동-재개-규격)을 기준으로 검토한다. 일반 결과는 `Result`, 진행 기록에도 남길 보상은 `Notice`를 쓴다. 사건 끝에 관례적으로 `PressAnyKey()`를 붙이지 않는다.
- [ ] 1-52에서 푯말을 한 번 확인하고 좌표가 남은 채로 레버까지 이동한다. 레버 작동 결과로 글이 교체되고 즉시 이동할 수 있는지 본다. 장소 안내 푯말도 현재 같은 방식으로 유지한다.
- [ ] 가이아 테라 성주의 물의 열쇠 지급 장면에서 대화가 끝난 뒤 경험치와 열쇠만 남는지 확인한다. 휴식·장비 변경·상점 구매 후에는 결과가 남고 메뉴 취소로 지워지지 않아야 한다.
- [ ] 무작위 전투 후 정산, 고정 전투 뒤 이어지는 대사, 즉시 맵을 옮기는 장면을 따로 확인한다. 전환 직전 읽어야 할 내용이 있으면 한 번만 기다린다.

## 재개 지점

1. 개발자 모드에서 **1부 → 7장 → `1-46 라바 게이트 앞`**을 연다. 이번에는 `(25,21)`에서 북쪽으로 두 번 눌러 임페리엄 마이너 입장 물음이 뜨는 것까지 확인했다. 다음에는 **예**를 골라 경비 전투, 로드안 대화, `E1_Imperium (25,6)` 도착까지 확인한다.
2. 이어서 **1부 → 8장 → `1-52 푯말과 레버`**를 연다. `(29,43)`의 푯말이 레버 위치를 알려 주는 것까지 확인했다. 다음에는 푯말을 읽고 `(25,27)` 레버를 밟아 성문이 나타나는지 확인한다.
3. 전투 기술 메뉴의 색상 표기 제거는 Chrome에서 확인했다. 검은 배경에서 일부 기술 개수와 MP 비용이 어둡게 보였으므로, 메뉴를 다시 손볼 때 글자 대비도 확인한다.

로컬 서버가 살아 있으면 [개발자 모드](http://127.0.0.1:5320/Lore2026/?dev=1)를 다시 연다. 세션이 종료됐으면 아래 작업 환경으로 새 브라우저를 띄운다. 현재 브라우저 탭은 `1-54` 전투 기술 메뉴 재검증 위치에 있다. 검증 캡처는 `%TEMP%\lore2026-browser-check`에 있다.

## 지금 상태

- **무엇:** 로어 3부작(1993 「또 다른 지식의 성전」 · 1994 「다크 메이지 실리안 카미너스」 · 1995 「비전 속으로」) 복각. Flutter 앱이고, 사건은 `assets/ep1` · `ep2` · `ep3` 의 cm2 대본에 있다.
- **정본은 원작 Pascal 소스다.** https://github.com/smgal/LoreTrilogy_1993
  - 기획서·공략집·기억과 다르면 소스를 따른다. 사용자가 확인한 원칙이다.
  - 파일은 **조합형** 한글이다. `iconv -f cp949` 는 깨지고 Python `bytes.decode('johab')` 로 읽힌다.
  - UTF-8 참조본은 [reference/pascal_utf8](reference/pascal_utf8/README.md), 원본 저장소는 `C:/_GIT_2026/LoreTrilogy_1993` 에 있다. 변환 예외와 기준 커밋은 참조본 안내를 본다.
  - 1부 `LORE_1993_src`, 2부 `DARK_1994_src`, 3부 `MYST_1995_src`.
- **설계 자료:** `~/_GIT/SMG_GameDesignVault/LORE_TRILOGY` — `GameDesign`(기획서, 편마다 부록 A) · `Walkthrough`(공략집).
- **Git (2026-11-30 당시):** 로컬 `main`과 `origin/main`의 기준 커밋은 `a1d3f85`였고 공개 Pages도 해당 커밋에서 성공했다. 현재 기준은 문서 상단을 참고한다. [GitHub Pages](https://smgal.github.io/Lore2026/)
- **확인한 결과 (2026-11-30):**
  - 앱 테스트 75개와 Dart 패키지 5개의 테스트가 모두 통과했다.
  - 앱 정적 분석은 정보 메시지 35건과 함께 종료 코드 0으로 통과했다.
  - CM2 검사기에서 대본 72개, 오류 0건, 경고 2건(`COMPANIONS_MET`, `JOINED_POLLUX`)을 확인했다. 잘못된 명령을 넣은 임시 대본은 종료 코드 1로 실패했다.
  - Pages 경로를 사용하는 로컬 웹 릴리스 빌드와 `actionlint` 검사가 통과했다.

## 이번 작업

- 개발자 모드에서 1~3부 165개 장면을 메뉴로 골라 실제 맵으로 이동했다. 시작 맵과 좌표, 플래그, 변수 값을 확인한다. `1-57`과 `2-39`는 입장 연출 전후 좌표를 보고, `3-53`은 엔딩 B 저장과 제목 복귀까지 확인한다. [장면 검증](test/dev/dev_scenes_test.dart)
- 동료 이름이 개인 상태와 사람 선택 메뉴에서 비던 문제를 수정했다. 메뉴, 시설, CM2 대사에서 현재 편의 이름 표를 사용한다. Chrome에서 동료 목록과 베텔규스 개인 상태 화면을 확인했다. [이름 조회](lib/application/world_text.dart) · [회귀 테스트](test/flow/title_to_castle_lore_test.dart)
- 전투 기술 메뉴에서 `@F`, `@8`, `@@`가 그대로 보이던 문제를 수정했다. 선택 창은 색을 표시하고 화면에 보이는 글자로 너비를 잰다. 최신 Chrome 빌드에서 기술 그룹과 개별 기술 목록을 확인했다. [선택 창](lib/presentation/panels/window_view.dart) · [회귀 테스트](test/presentation/panels/selection_box_test.dart)
- 기존 CM2 검사기를 CI의 `cm2_script` 작업에 연결했다. 스크립트 오류가 발생하면 해당 작업이 실패하고 Pages 게시 조건을 통과하지 못한다. [CI 설정](../.github/workflows/ci.yml)

### 1부 Chrome 플레이 확인

| 장면 | 확인한 동작 |
| --- | --- |
| `1-01` | 로드안의 첫 대화 |
| `1-10` | 라스트디치 성주의 메이저 미라 의뢰 |
| `1-18` | 가이아 테라 성주의 황금의 봉인 의뢰 |
| `1-25` | 경험치 40,000과 물의 열쇠 지급 |
| `1-33` | 히드라 처치 보고와 경험치 150,000 지급 |
| `1-37` | 경험치 300,000과 늪의 열쇠 지급 |
| `1-46` | 임페리엄 마이너 입장 물음 |
| `1-52` | 푯말이 레버 위치 `(25,27)`를 안내 |
| `1-54` | 판저 바이퍼 전투 승리, 로드안과 에인션트 이블 연출, 반신반인 승격 |

`1-54`에서는 베텔규스의 화염 지대로 승리했다. 장면의 베텔규스는 대마법사이며, 현재 계급 규칙에서 사용할 수 있는 무기 계통이 없어 일반 공격이 맨손으로 표시된다. 머린은 이 전투에서 의식불명이 됐다. [계급 규칙](../packages/lore_world/lib/src/data/class_table.dart)

## 최근에 끝낸 일

### 1부 연출 2개 (원작 소스 순서대로)
- 판저 바이퍼를 이긴 뒤의 반신반인 장면 (`ep1/DungeonEvil.cm2`, LORESPEC.PAS:2045~2065)
  - 지도 칸에 「로드안」「에인션트 이블」 이름만 띄운다. 새 동사 `Battle::ShowEnemyNames` · `Battle::HideEnemyNames`.
- 엔딩 「이 게임의 끝마무리에 공헌한 인물」 (`ep1/Chamber.cm2`, LOREEND.PAS:127~212)
  - 줄마다 1부 인물 그림을 붙인다(`Letter::AddPicture`, 방식 `LETTER_CREDITS`). 원작과 다른 곳 하나: 배경이 바닥 무늬가 아니라 검은 바탕이다.
- 이로써 cm2 대본에 남은 TODO 표시는 0건이다.

### 개발자 모드 — 시나리오 중간에서 시작하기
- 사용법과 장면 자료 쓰는 법은 [README.md](README.md) 에 있다.
- 장면 165개: 1부 60 · 2부 45 · 3부 60(충성 · 반역 · 795년 갈래 포함). 자료는 `assets/dev/ep1.json` ~ `ep3.json`.
- 켜는 법:
  - 제목 화면 맨 아래 「[개발] 개발자 모드 켜기」. 고른 값은 다음 실행에도 기억한다.
  - 웹 주소에 `?dev=1`, 또는 데스크톱 실행 옵션 `--dart-define=LORE_DEV=true`.
- 코드: `lib/application/dev/` (`dev_mode.dart` 스위치 · `dev_scenes.dart` 자료 해석 · `dev_jump.dart` 건너뛰기와 메뉴)
- 일행을 맞추는 규칙:
  - 기술치는 「20 + 레벨 × 5」다.
  - 레벨 8 이상이면 마법사 계열 동료를 대마법사로 올린다.
  - 장비는 레벨에 맞는 값(500 × 레벨² + 500) 안에서 가장 비싼 것을 고른다.
  - 횃불은 기본 5(최대치)이다.
- 테스트 `test/dev/` 21개에서 장면 자료, 실제 입장 상태, 지정 목표 칸까지의 도달 가능성을 확인한다.

### 버그 수정 (2026-11-18)
| 증상 | 고친 곳 | 시험 |
|---|---|---|
| 전투 중 아래 상태 창 생명력이 안 바뀜 | `presentation/panels/status_panel.dart` — 전투 중에는 `HDCm2BattleAdapter().active` 의 값을 보인다 | 웹에서 확인 |
| 머리글이 있는 긴 글(1부 오프닝)의 마지막 줄이 「계속하려면 누르십시오」를 덮음 | `presentation/host/flutter_ui_host.dart` `linesPerPage` — 머리글이 없으면 13줄, 한 줄 머리글이면 10줄 | `test/presentation/host/dialog_page_test.dart` |
| 주인공 만들기 6번 질문의 긴 선택지가 잘림 | `presentation/panels/window_view.dart` `selectionBox` — 가장 긴 줄에 맞춰 창을 넓히고 화면 안으로 옮긴다 | `test/presentation/panels/selection_box_test.dart` |
| 맵에서 짧게 누른 키(걷기 · 말 걸기)가 무시됨 | `presentation/input/input_dispatcher.dart` 가 키가 내려간 순간을 `virtual_input_state.dart` 에 적고, `panels/player_sprite.dart` 가 다음 화면에서 한 번 쓴다 | 웹에서 확인 |
| 상태 칸에 「의식 불명」이 「의식 늘」로 잘림 | `status_panel.dart` — 칸보다 긴 글은 줄여서 보인다 | 웹에서 확인 |

- 「안 영기」 띄어쓰기는 **고치지 않았다.** 원작 1부 오프닝이 「제작자  안 영기  드림」으로 쓴다(LOREHELP.PAS:27). 3부 원작은 「안영기」와 「안 영기」를 둘 다 쓰고, 대본은 줄마다 원작대로다.

## 다음 할 일 (사용자와 정한 순서)

1. **개발자 모드로 장면을 직접 돌려 보기.** 위 재개 지점의 1부 두 장면을 이어서 확인한 뒤 2부와 3부의 대표 장면을 웹에서 점검한다. 이전 점검에서 3부 `3-47` 반역 직후 장면을 실행했다.
2. **기획 결정이 필요한 항목 (부록 A).** 사용자가 「나중에 전체적으로 보자」고 미뤘다. 2번을 하다 막히는 항목부터 사용자에게 묻는다.
   - 1부 21건 · 2부 15건 · 3부 20건, 모두 56건 (`GameDesign/1st|2nd/11_부록A_원작동작과_버그.md`, 3부는 `GameDesign/15_부록A_원작동작과_버그.md`).
   - 이미 정한 것:
     - 3부 트롤킹 협상 금액은 금화 20,000 이다.
     - 1부 수용소 병사가 다시 덤비는 것은 원작대로 둔다.
     - 3부 하데스 테라로 가는 동굴(HdsGate) 출구는 원작대로 없다. 반역 루트가 아닐 때 입구를 막을지는 아직 정하지 않았다.
   - 게임을 끝낼 수 없게 되는 것이 먼저다. 3부 예:
     - 빛의 성에 걸어서 들어갈 수 없다.
     - 이동 구슬만 가지고 신전 섬에 건너가면 돌아올 수 없다.
     - 코볼트킹 탈출 전투에서 주인공이 혼자면 도망칠 수 없다.
3. **최종 배포 전에** `lib/application/dev/dev_mode.dart` 의 `HDDevMode.switchOnTitle` 을 `false` 로 바꾼다. 제목 화면의 켜기 · 끄기 줄이 사라진다.

## 작업 환경

### 시험 · 검사
```bash
cd lore2026_app
flutter test                    # 앱 테스트 75개
flutter test test/dev/          # 개발자 모드 장면 165개
flutter analyze --no-pub --no-fatal-infos

cd ../tools/lore_cm2_check
dart pub get
dart run bin/check.dart --assets ../../lore2026_app/assets   # 파일 72 · 오류 0 · 경고 2
```

### 웹 빌드와 서버

Windows에서 로컬 서버가 종료됐으면 `lore2026_app` 폴더에서 다음 명령으로 다시 연다. 브라우저 주소는 `http://127.0.0.1:5320/?dev=1`이다.

```powershell
flutter run -d web-server --release --web-hostname=127.0.0.1 --web-port=5320
```

Pages와 같은 경로를 점검할 때는 `flutter build web --release --base-href /Lore2026/`으로 빌드하고 `build/web`을 `/Lore2026/` 아래에 제공한다. 기본 경로의 빌드 결과를 직접 제공하려면 다음 명령을 쓴다.

```bash
cd lore2026_app
flutter build web --release
cd build/web && python3 -m http.server 5320 --bind 127.0.0.1   # http://127.0.0.1:5320/?dev=1
```

### 브라우저로 확인하기
- 웨일 카나리아는 원격 디버깅이 꺼져 있다. 사용자의 브라우저를 다시 띄우지 않고 **따로 헤드리스 크롬**을 쓴다.
  ```bash
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
    --remote-debugging-port=9333 --user-data-dir=<임시 폴더>/chrome_prof \
    --window-size=1600,960 http://127.0.0.1:5320/
  ```
- Windows에서는 별도 프로필로 Chrome을 띄운다. 로컬 서버를 새로 열었으면 `$url`에 그 주소를 넣는다.
  ```powershell
  $profile = Join-Path ([IO.Path]::GetTempPath()) ('lore-chrome-' + [Guid]::NewGuid())
  $url = 'http://127.0.0.1:5320/?dev=1'
  Start-Process -FilePath 'C:/Program Files/Google/Chrome/Application/chrome.exe' -WindowStyle Hidden -ArgumentList @('--headless', '--remote-debugging-port=9333', "--user-data-dir=$profile", '--window-size=1360,900', $url)
  ```
- 조종은 [tool/cdp.mjs](tool/cdp.mjs)로 한다. Windows에서는 Node 22의 내장 WebSocket으로 실행했다.
  ```bash
  node tool/cdp.mjs nav "http://127.0.0.1:5320/?dev=1" 7000 -- key ArrowDown 3 -- key Enter -- sleep 800 -- shot /tmp/a.png
  ```
- **다시 빌드한 뒤에는 캐시를 무시하고 다시 읽는다.** 그냥 열면 브라우저가 예전 `main.dart.js` 를 쓴다.
  ```bash
  node tool/cdp.mjs cdp Network.enable -- cdp Network.setCacheDisabled '{"cacheDisabled":true}' -- cdp Page.reload '{"ignoreCache":true}' -- sleep 7000
  ```
- 개발자 모드에서 1-54 로 가는 키 순서 (제목 화면에서): `ArrowDown 3` → `Enter` → `Enter`(1부) → `ArrowDown 8` → `Enter`(9장) → `ArrowDown 1` → `Enter`.

### 셸
- `grep` 은 셸 함수로 감싸여 있어 결과가 없을 때 아무것도 찍지 않는다. `/usr/bin/grep` 을 쓴다.

## 알아 둘 규칙과 함정

- **좌표:** 대본 좌표는 1부터, 엔진 안(`pendingNavigation`)은 0부터다.
- **맵 상태:** 다른 맵의 칸 변화는 저장하지 않는다. 맵에 들어올 때 `FLAG_MAP` 이 플래그를 보고 다시 칠한다. 그래서 한 시점은 「플래그 + 변수 + 일행 + 자리 + 시각」으로 다시 만들 수 있다. 개발자 모드가 이 성질을 쓴다.
- **개발자 모드 장면의 한계:**
  - 진행 플래그만 넣었고, 보물 상자 플래그는 넣지 않았다. 가진 돈은 어림값이다.
  - 장면마다 켠 플래그 조합은 대본을 읽고 정했다. 원작으로 확인한 것이 아니다.
  - `ending: true` 장면은 입장 순간의 상태를 기록한 뒤 엔딩과 제목 화면 복귀를 확인한다.
  - 반역 루트의 예약 사건은 1분 뒤로 줄여 두었다 (`timer [1, 1]` 등).
- **대화 창 한 쪽:** 줄 수는 `HDFlutterUiHost.linesPerPage` 가 패널 배치로 셈한다. 패널(`console_panel.dart`)의 여백 · 간격을 바꾸면 이 셈도 맞춘다.
- **선택 창 너비:** 그 자리의 기본 글씨(`DefaultTextStyle`)로 잰다. 테마가 글자 사이를 띄워서, 글꼴과 크기만으로 재면 짧게 나온다.
- **cm2 에 동사를 더하면** `assets/common/cm2_symbols.json` 도 고친다. 검사기와 앱이 이 표 하나를 읽는다. 안내는 [CM2_GUIDE.md](CM2_GUIDE.md).

## 사용자가 정해 둔 것

- 답은 한국어로 한다.
- 새 하위 에이전트(sub agent)를 만들지 않는다.
- 커밋은 요청이 있을 때만 한다. 커밋 메시지는 항상 한국어 한 줄로 작성한다.
- GitHub 이슈와 PR을 만들 때는 항상 `smgal`을 담당자로 지정한다.
- 원작 동작을 말할 때는 원작 소스를 열고 줄 번호와 함께 말한다. 찾지 못했으면 「찾지 못했다」고 쓰고, 「없다」고 쓰지 않는다.
- 3부 하데스 테라 입구 같은 부록 A 항목은 「나중에 전체적으로」 보기로 했다.
