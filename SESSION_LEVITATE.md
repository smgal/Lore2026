# 세션 시작 문서 — 「공중 부상 (Levitate)」 기획 논의 및 개선

> **새 세션 에이전트 안내**
> 이 파일은 직전 세션(실수로 `LoreDes2026` 워크스페이스에서 열림)에서 진행한 **「공중 부상(`Levitate`) 마법과 지형 통과 규칙」** 조사·기획 논의를 `Lore2026` 워크스페이스에서 바로 이어가기 위해 만든 연결 문서다.
> 세션을 시작하면 먼저 아래 두 문서를 읽고 사용자와 논의를 이어가라.
> 1. [lore2026_app/HANDOFF.md](lore2026_app/HANDOFF.md) — 현재 작업 트리 상태 및 **「사용자가 정해 둔 것」**(한국어 응답, 하위 에이전트 생성 금지, 요청 시에만 커밋, 원작 동작 언급 시 Pascal 소스와 줄 번호 명시)
> 2. [lore2026_app/docs/levitate_design.md](lore2026_app/docs/levitate_design.md) — 직전 세션에서 전수 조사를 마치고 정리해 둔 상세 분석 및 4가지 설계 선택지 본문

---

## 1. 직전 세션 대화 맥락 요약

1. **핵심 기획 고민**:
   - `공중 부상`(`magic.levitation`, 고전 RPG의 `Levitate`)은 바닥이 없는 절벽·계곡 지형을 통과하는 마법으로, 습득 전까지 특정 구역을 못 지나가게 막는 레벨링/기술치 게이트 역할을 한다.
   - 그런데 이론상 몸이 공중에 뜨면 바닥 없는 절벽뿐 아니라 **물(`water`)**과 **늪(`swamp`)**도 건널 수 있어야 자연스럽다.
   - 반면 `공중 부상`(변화 기술치 30) 하나로 물·늪까지 자유 통과하게 만들면 상위 마법인 **`물위를 걸음`(기술치 40)**·**`늪위를 걸음`(기술치 50)**의 역할이 무너지고 중후반 수로 게이트가 조기에 열리는 딜레마가 있다.
2. **확인 완료된 사실 (`Lore2026` + 원작 Pascal 전수 대조)**:
   - **맵 이식 현황**: `Lore2026`에는 1부 27개 + 2부 17개 + 3부 24개 = **원작 전체 68개 맵과 72개 `.cm2` 대본이 100% 이식 완료**되어 미이식 구간이 없다.
   - **`공중 부상` 실제 사용처**: 1·2·3부 68개 맵 전체에서 **단 3곳**뿐이다.
     - **1부 `이블 실`** (`E1_EvilSeal`, 3장 권장 Lv.6 — 쌍둥이 성인 라스트디치성 북쪽 안뜰 `피라미드`에서 `오이디푸스의 창`을 얻은 직후, 게이트로 연결된 배리언트 피플즈성 북쪽 안뜰 던전 `이블 실` 입구부터 전면 심연이라 극초반부터 필수)
     - **2부 `흉성의 단서`** (`E2_Clue`, 3장 권장 Lv.6 — 네 구석 레버 주변 심연)
     - **3부 `트롤 마을`** (`E3_TrolTown`, 5장 권장 Lv.8~9 — 중앙 계곡, 다리 복구 전 미시전 시 즉사)
   - **지형 판정 구조의 차이**:
     - **물(`water`)**: 유일한 **통행 차단(Hard Gate)** (`waterWalk > 0` 필요). 3부 `드라코니안 마을` 호수 `(65,101)` 금빛 인어 대사에도 *"물 위를 걷는 마법 때문에 전혀 끌려 들어가지 않았다"*가 명시됨.
     - **늪(`swamp`)**: 통행 차단이 아니라 레벨 1부터 누구나 걸어 들어갈 수 있는 **중독 위험 지형**(`swampWalk == 0`이면 매 걸음 행운 판정 중독). 게다가 1부 `이블 갓`(`E1_EvilGod`)에서는 `늪위를 걸음`이 켜져 있으면 오히려 늪 속 레버를 못 당기는 역기믹이 있음.
     - **비행 부츠(`item.flying_boots`)**: 원작 2·3부(`DARKMENU.PAS:1501-1507`, `MYSTMENU.PAS:1844-1850`)와 `Lore2026` 모두 잡화점에서 **금화 1,000**에 팔며, 사용 시 **`levitation` + `waterWalk` + `swampWalk` 3종을 동시에 `255`로 켠다**.

---

## 2. 바로 열어 볼 관련 코드 및 대본 경로

- **변화 마법 테이블 / 시전 규칙**:
  - [packages/lore_world/lib/src/data/spell_table.dart](packages/lore_world/lib/src/data/spell_table.dart) (`98~107`줄, `SpellSchool.change`)
  - [packages/lore_world/lib/src/rules/magic.dart](packages/lore_world/lib/src/rules/magic.dart) (`255~282`줄, `castFieldSpell`)
- **필드 걸음·지형(늪·용암·물) 및 휴식 해제 규칙**:
  - [packages/lore_world/lib/src/rules/field.dart](packages/lore_world/lib/src/rules/field.dart) (`272~309`줄)
  - [packages/lore_world/lib/src/domain/calendar.dart](packages/lore_world/lib/src/domain/calendar.dart) (`147, 184~188`줄)
- **비행 부츠 아이템 정의 및 효과**:
  - [packages/lore_world/lib/src/data/item_table.dart](packages/lore_world/lib/src/data/item_table.dart) (`80`줄)
  - [packages/lore_world/lib/src/rules/items.dart](packages/lore_world/lib/src/rules/items.dart) (`166~170`줄)
- **앱 타일 통행 판정 및 이동 마법 착지 판정**:
  - [lore2026_app/lib/domain/map/tile_properties.dart](lore2026_app/lib/domain/map/tile_properties.dart) (`134~156`줄, `isUnitPassable`)
  - [lore2026_app/lib/application/field_magic.dart](lore2026_app/lib/application/field_magic.dart) (`105~116`줄, `_canLand`)
  - [lore2026_app/lib/application/tile_event_dispatcher.dart](lore2026_app/lib/application/tile_event_dispatcher.dart)
- **관련 CM2 대본**:
  - `공중 부상` 검사 3곳: [EvilSeal.cm2](lore2026_app/assets/ep1/EvilSeal.cm2) (`134`줄) · [Clue.cm2](lore2026_app/assets/ep2/Clue.cm2) (`111`줄) · [TrolTown.cm2](lore2026_app/assets/ep3/TrolTown.cm2) (`408`줄)
  - `늪위를 걸음`·`물위를 걸음` 연관 기믹: [EvilGod.cm2](lore2026_app/assets/ep1/EvilGod.cm2) (`56~59`줄) · [DracTown.cm2](lore2026_app/assets/ep3/DracTown.cm2) (`603~605`줄)

---

## 3. 이 세션에서 이어갈 논의 주제

[lore2026_app/docs/levitate_design.md](lore2026_app/docs/levitate_design.md) §4~§5에 정리된 아래 4가지 방향과 세부 항목을 사용자와 함께 검토해 결정한다.

1. **안 A (원작 동선 보존 + 개연성·효용 보강)**: 저고도 지면 반발 부상으로 정의 + `공중 부상` 상태로 물 진입 시 안내 피드백 대사 출력 + 늪(독기) 중독 확률 경감 / 용암 복사열 피해 경감 / 바닥 함정 회피 등 부가 효용 부여
2. **안 B (단거리 체공 vs 장거리 수면 보행 분담)**: `공중 부상`으로도 1~3칸 좁은 물줄기는 부양력을 크게 소모하며 건널 수 있게 하고, 넓은 강·호수는 `물위를 걸음`이 필요하도록 역할 분담 (기존 68개 맵 숏컷 영향 검수 필요)
3. **안 C (명칭·설명 및 `비행 부츠` 위계 정리)**: 주문 설명/어감을 저고도 부유로 명확히 하고, 2·3부 잡화점 `비행 부츠`(금화 1,000, 3종 버프 동시 부여) 가격·수급 밸런스 재검토
4. **안 D (주문 통합 및 초반 던전 재편)**: `공중 부상`을 만능 비행으로 합치고 해금 시점을 늦추는 대신 초반 절벽 던전(`이블 실`, `흉성의 단서`) 기믹과 변화 마법 슬롯을 재설계

*(논의나 구현이 마무리된 뒤 이 루트 임시 파일 `SESSION_LEVITATE.md`는 삭제해도 된다. 본문 기록은 `lore2026_app/docs/levitate_design.md`와 `lore2026_app/HANDOFF.md`에 남아 있다.)*
