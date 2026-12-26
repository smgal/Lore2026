# 다국어 번역·현지화 및 NPC 호칭 가이드

이 문서는 다국어 리소스(`lore2026_app/assets/common/language_*.json`), 용어집(`tools/lore_translation_terms.json`), CM2 대사 치환, NPC 프로필 호칭을 수정하거나 감수할 때 따라야 하는 도메인 기준서입니다.

---

## 1. 지원 언어 및 카탈로그 구조

- **지원 모드 (`HDLanguage`)**: 한국어(`ko`), 영어(`en`), 일본어(`ja`), 중국어 간체(`zh-Hans`), 중국어 번체(`zh-Hant`) + 4대 종족 문자 모드(`orc`, `troll`, `kobold`, `draconian`).
- **카탈로그 위치**: `lore2026_app/assets/common/language_<ID>.json`
  - 한국어 저작 원문은 CM2 대본, NPC `profile.json`, 개발 장면(`assets/dev/ep*.json`), Dart 소스 코드에 두고 `tools/lore_language_catalog.dart`로 `language_ko.json`을 생성한다.
  - 맵 표시 이름은 `map.<논리 맵 ID>.title`, NPC는 `npc.ep<N>.<id>.name|unknownName|epithet|fullName`, 개발 장면은 `dev.<id>.<field>` 키를 사용한다.
- **인자 및 태그 보존 규칙**:
  - 동적 인자(`{arg0}`, `{arg0:possessive}`, `{arg0:object}`, `{arg0:count:step:steps}`), CM2 슬롯(`{주인공}`, `{$변수}`, `{$변수:조사}`), 종족 언어 태그(`{orc:글:...}`, `{kob:말:...}` 등), 색상 태그(`@B...@@`), 아이콘, 개행(`\n`), 탭(`\t`) 수가 원문과 일치해야 한다.
  - 플레이어 입력 이름은 `LoreMessages.literalName()` / `revealNames()`로 보존되어 카탈로그 번역을 거치지 않는다.
  - 원작 퍼즐 단서인 영어·프랑스어 예언문 및 코드/명령어 표기는 원문을 보존한다.

---

## 2. 카탈로그 갱신 및 검증 절차

1. **기존 문장 수정 시**:
   - 먼저 `language_ko.json`에서 기존 리소스 ID와 원문을 확인한다.
   - 소스(CM2/Dart/프로필)와 `language_ko.json`의 동일 ID에 새 원문을 반영하고, 4개 외국어 카탈로그(`en`, `ja`, `zh-Hans`, `zh-Hant`)의 동일 ID도 함께 수정한다.
2. **용어집 동기화 (필수)**:
   - 수정한 원문이나 리소스 ID가 `tools/lore_translation_terms.json`에 등록되어 있으면 반드시 용어집 값도 함께 갱신한다(불일치 시 `--check` 및 CI 실패).
   - 한국어 원문이 같아도 문맥별(예: 좁은 HUD 약어 vs 일반 명칭, NPC `name` vs `epithet`)로 번역을 다르게 써야 할 때는 용어집에 **정확한 리소스 ID 키**로 등록하면 원문 키보다 우선 적용된다.
3. **생성 및 검사 명령 (저장소 루트에서 실행)**:
   ```powershell
   # 한국어 카탈로그 재생성 (2회 실행 시 결과가 동일해야 함)
   dart '--packages=packages/lore_world_text/.dart_tool/package_config.json' tools/lore_language_catalog.dart

   # 4개 외국어 카탈로그 ID·슬롯·태그·미번역 한글·용어집 일치 검사
   dart '--packages=packages/lore_world_text/.dart_tool/package_config.json' tools/lore_language_catalog.dart --check
   ```
   - 맵 제목이 변경된 경우 맵 에디터 `GET /api/ai/maps`의 `{name, title}` 배열 JSON을 만들어 `--map-titles=<파일>` 옵션으로 반영한다.
   - 대량 초안 보조가 필요할 때만 `python tools/lore_translation_draft.py <model-dir> en ja zh-Hans zh-Hant`를 선택적으로 사용한다(기존 번역 보존, 번체는 OpenCC `s2twp` 기반).

---

## 3. 고유 지명 · 인물명 의도적 현지화 원칙 (임의 음차 환원 금지)

아래 지명과 NPC 호칭은 단순 오역이 아니라 **세계관 분위기·서사 스포일러 방지·고증을 위해 확정한 공식 현지화 명칭**이다. 번역 수정이나 감수 시 원어 음차로 되돌리지 않는다.

### 3-1. 주요 지명 및 작품명
- **3부작 원작 공식 영문명**:
  - 1부: `The Codex of Another Lore` (`LOREHELP.PAS:161`)
  - 2부: `Dark Mage Cyllian Cominus` (`DARKEND.PAS:229`, 일·중은 한국어 발음 기준 `シリアン・カミナス` / `西利安·卡米努斯` 통일 유지)
  - 3부: `Into the Mystic` (`MYSTTITL.PAS:236`)
- **의도적 현지화 지명**:
  - `노티스` (`E1_Notice`): `Cave of Vigilance` / `警戒の洞窟` / `警戒洞窟`
  - `머디` (`E1_Muddy`): `The Mire` / `泥濘の地` / `泥沼之地`
  - `이블 컨센트레이션` (`E1_EvilConc`): `Nexus of Evil` / `邪悪の結節点` / `邪恶枢纽` / `邪惡樞紐`
  - `이블 실` (`E1_EvilSeal`): `Seal of Evil` / `邪悪の封印` / `邪恶封印` / `邪惡封印`
  - `그라운드 게이트` (`dryland_gate`): `Dryland Gate` / `ドライランドゲート` / `干陆之门` / `乾陸之門`
  - `배리언트 피플즈성`: `Castle Valiant` / `ヴァリアント城` / `瓦利安特城`
  - `임페리엄 마이너` / `임페리엄 마이너성`: 영·일은 라틴어풍 격식명 `Imperium Minor (Castle)` / `インペリウム・マイナー(城)` 유지, **중국어는 뜻풀이 기준인 `小帝国` / `小帝国城` (`小帝國` / `小帝國城`)**으로 전 에피소드 통일.
  - `라스트 셸터` (`E1_LastShelter`): `Last Shelter` / `ラスト・シェルター` / 중국어 뜻풀이 **`最后避难所` / `最後避難所`**.

### 3-2. 주요 NPC 명칭 및 필수 금칙 규칙
- **`지니어스 기` (`genius_kie`) 필수 금칙**: 모든 언어에서 **‘천재’(`genius` / `天才` / `천재`)라는 단어가 직접 들어가면 안 된다.**
  - `ko`: `name`/`fullName=지니어스 기`, `epithet=천부의 재능`
  - `en`: `name=Kie`, `epithet=The Prodigy`, `fullName=Kie the Prodigy`
  - `ja`: `name=ギ`, `epithet=天賦の才`, `fullName=天賦の才、ギ`
  - `zh-Hans` / `zh-Hant`: `name=基`, `fullName=基`, `epithet=天赐奇才` / `天賜奇才`
- **주요 NPC 공식 영문·다국어 호칭**:
  - `네크로만서` (인물 `canopus` / `false_necromancer`): **`Nexomancer`** / `ネクソマンサー` / `奈克索曼瑟` (일반 직업 `강령술사`만 `Necromancer`로 구분)
  - `에인션트 이블` (`ancient_evil`): EN **`Malveil`** (`fullName`: `Malveil, the Ancient Evil` — 3부의 진실이 1부 이름에 드러나지 않도록 유지), JA `エンシェント・イーヴル`, ZH `太古之恶` / `太古之惡`
  - `아스트랄 머드` (`astral_mud`): EN **`Astramire`** (`Astramire, the Otherworlder`), JA `アストラル・マッド`, ZH `星界魔泥`
  - `로어 헌터` (`lore_hunter`): EN **`Lorewarden`** (`Captain of the Lore Vanguard`), JA `ロア・ハンター` (`ロア特務隊`), ZH `罗尔守护者` (`罗尔先锋队`)
  - `악마 사냥꾼` (`devil_hunter`): EN **`Hellstalker`** (`Hellstalker, the Devil Hunter`)
  - `남십자성의 전사` (`southern_cross_warrior`): EN **`Cruxblade`** (`Cruxblade, the Warrior of the Southern Cross`)
  - `쇠돌이` (`soedori`): 마징가 Z 패러디 고증 — EN **`Koji Kabuto`**, JA **`兜甲児`**, ZS **`兜甲儿`**, ZT **`柯國隆`**
  - `아키메이지` / `아키몽크` (1부 최종전): 원작 철자 **`ArchiMage`** / **`ArchiMonk`** 유지 (`hasDialogue: false` 프로필)
  - 제2부 `헤라클레스`·`타이탄`의 `unknownName`(`전사`): **`Paladin`** / **`聖騎士`** / **`圣骑士`** 유지
- **구두점 규칙**: 일본어 `fullName`에서 이름 내부 중점(`・`)과 직함이 겹칠 때는 독점(`、`)으로 구분한다(예: `悪の戦士、ネクソマンサー`). 중국어 `fullName`은 직함과 이름 사이에 `·`를 두지 않는다(예: `邪恶战士奈克索曼瑟`).

### 3-3. UI 약어 및 장르 용어 기준
- **영어 좁은 HUD·패널 약어**: 상태표(`Good`, `Poison`, `Uncon`, `Dead`, 헤더 `AC`, `Lv`), 전투 적 목록(`Uncon`, `Dist`), 정보 패널(`Read`/`Hear`, `Log`, `Dark`, `Soul`), 8대 능력치(`STR`, `AGI`, `MEN`, `ACC`, `CON`, `LCK`, `END`, `RES`), 대각선 방위(`NE`, `NW`, `SE`, `SW`), 초능력(`ESP`, `X-Ray`, `Mind`), 달 위상(`New Moon`, `1st Qtr`, `3rd Qtr`), 전투 판정(`Adv`, `Disadv`). 약어 마침표(`.`)는 쓰지 않는다.
- **TRPG·판타지 표준 용어**: 장비는 `equip / unequip`, 마법·주문명은 Title Case 클래식 RPG 명사구(`Disable Magic`, `Cause Fear`, `Create Food`, `Dancing Sword`, `Teleportation`, `Terrain Change` 등)를 쓰며, 중국어의 일반 몬스터·무기·방어구는 인명식 음차가 아닌 판타지 뜻풀이 한자어(`狼`, `双足飞龙`, `矮人`, `食人魔`, `宝箱怪`, `独眼巨人`, `~巨人`, `~魔像`, 금속·오색룡, `细剑`, `波刃大剑`, `布面铁甲`, `札甲` 등)를 사용한다.

---

## 4. 편별 주요 NPC 독립 대화 구조 및 크로스 에피소드 ID

- 주요 NPC 프로필과 대본은 `lore2026_app/assets/ep<N>/npcs/<id>/profile.json` 및 `dialog.cm2`에 두며 `pubspec.yaml`에 등록한다.
- 동일 인물은 에피소드를 넘어 같은 ID를 사용한다:
  - **1·2·3부 공통**: `ahn_young_kie`(안영기), `canopus`(네크로만서/카노푸스, 1부 사칭자는 `false_necromancer`), `lord_ahn`(로드안)
  - **1·2부 공통**: `imprisoned_knight`, `lastditch_lord_e1`, `lore_hunter`, `mad_joe`, `mercury`(1부 전직 도둑=2부 머큐리, `DARKTALK.PAS:235`), `polaris`, `red_antares`
  - **1·3부 공통**: `ancient_evil`, `antares_jr`(1부 기사 영혼·3부 위저드 동명 연결)
  - **2·3부 공통**: `albireo`, `asmodeus`, `mephistopheles`
  - **별도 ID 분리**: 3부 `caminus` vs 2부 후손 `cyllian_caminus`(`MYSTTIME.PAS:184`, `MYSTTAL2.PAS:707`), 3부 성주(`lastditch_lord_e3`, `gaea_lord_e3`) vs 1·2부 성주, `canopus_will`·`albireo_will` 등 유골의 의지.
