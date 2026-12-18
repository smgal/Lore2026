// 순수 게임 규칙 — 브라우저(에디터 UI)와 node(dev 서버 AI API)가 공유한다.
// DOM 의존 없음. 내용은 lore2026_app 의 HDTileProperties / HDMapLoader 포팅.

export const SRC_TILE = 48; // 시트의 타일 원본 크기 (MV 표준)

export interface SheetRect {
  sx: number;
  sy: number;
  sw: number;
  sh: number;
}

/** 지면 데이터 값 → A5 인덱스 (HDMapLoader: d < 0x600 ? d : d - 0x600). */
export function a5Index(raw: number): number {
  return raw < 0x600 ? raw : raw - 0x600;
}

export const A5_BASE = 1536; // MV 에서 A5 타일 ID 시작값 (0x600)
export const A5_COLS = 8;
/** Lore_A5 한 페이지 타일 수 (HDTileProperties.a5PageSize = 128, 8열×16행). */
export const A5_PAGE = 128;
/** Lore2026 기본 A5 타일 수 (3페이지 = 384칸). 실제 이미지 로드 시 동적 크기를 우선 쓴다. */
export const DEFAULT_A5_COUNT = 384;

/** Lore_A5.png 픽셀 크기로부터 전체 A5 타일 개수를 계산한다. */
export function a5CountFromSize(width: number, height: number): number {
  const cols = Math.floor(width / SRC_TILE);
  const rows = Math.floor(height / SRC_TILE);
  return Math.max(A5_PAGE, cols * rows);
}

/** B 시트의 전체 열 수. 왼쪽 절반(0~127)과 오른쪽 절반(128~255)이 각각 B_COLS/2 열. */
export const B_COLS = 16;
export const B_HALF_COLS = B_COLS / 2;
export const B_COUNT = 256;
/** 야간 그림자 오버레이로 쓰이는 B 타일 구간 (240 + 사분면 비트). */
export const B_SHADOW_BASE = 240;

/**
 * 지면 raw 값(또는 A5 인덱스)의 A5 시트 좌표.
 * Lore2026 의 다중 페이지(128칸 단위 확장)를 모두 지원한다.
 */
export function a5Rect(raw: number, maxCount = DEFAULT_A5_COUNT): SheetRect | null {
  const idx = a5Index(raw);
  if (!Number.isInteger(idx) || idx < 0 || idx >= maxCount) return null;
  const row = Math.floor(idx / A5_COLS);
  const col = idx % A5_COLS;
  return { sx: col * SRC_TILE, sy: row * SRC_TILE, sw: SRC_TILE, sh: SRC_TILE };
}

/**
 * B 타일 ID(1..255)의 시트 좌표. MapTileSprites.objectSprite 포팅:
 * 왼쪽 절반(열 0~7)이 0..127, 오른쪽 절반(열 8~15)이 128..255.
 */
export function bRect(id: number): SheetRect | null {
  if (!Number.isInteger(id) || id <= 0 || id >= B_COUNT) return null;
  const half = B_COUNT / 2; // 128
  let row: number;
  let col: number;
  if (id < half) {
    row = Math.floor(id / B_HALF_COLS);
    col = id % B_HALF_COLS;
  } else {
    const localId = id - half;
    row = Math.floor(localId / B_HALF_COLS);
    col = B_HALF_COLS + (localId % B_HALF_COLS);
  }
  return { sx: col * SRC_TILE, sy: row * SRC_TILE, sw: SRC_TILE, sh: SRC_TILE };
}

// ── 통행/액션 규칙 (lore2026_app HDTileProperties 포팅) ────────────────

export const ACTION_NONE = 0; // BLOCK
export const ACTION_TALK = 1;
export const ACTION_SIGN = 2;
export const ACTION_EVENT = 3;
export const ACTION_ENTER = 4;
export const ACTION_WATER = 5;
export const ACTION_SWAMP = 6;
export const ACTION_LAVA = 7;
export const ACTION_CLIFF = 8;
export const ACTION_MOVE = 9;

export const ACTION_NAMES: Record<number, string> = {
  [ACTION_NONE]: 'BLOCK',
  [ACTION_TALK]: 'TALK',
  [ACTION_SIGN]: 'SIGN',
  [ACTION_EVENT]: 'EVENT',
  [ACTION_ENTER]: 'ENTER',
  [ACTION_WATER]: 'WATER',
  [ACTION_SWAMP]: 'SWAMP',
  [ACTION_LAVA]: 'LAVA',
  [ACTION_CLIFF]: 'CLIFF',
  [ACTION_MOVE]: 'MOVE',
};

export const ACTION_LABELS_KO: Record<number, string> = {
  [ACTION_NONE]: '막힘(벽)',
  [ACTION_TALK]: '대화(NPC)',
  [ACTION_SIGN]: '푯말',
  [ACTION_EVENT]: '이벤트(밟기)',
  [ACTION_ENTER]: '입구',
  [ACTION_WATER]: '물',
  [ACTION_SWAMP]: '늪',
  [ACTION_LAVA]: '용암',
  [ACTION_CLIFF]: '절벽',
  [ACTION_MOVE]: '통행(바닥)',
};

/** 통행 오버레이 색 (MOVE 는 표시하지 않음). */
export const ACTION_COLORS: Record<number, string> = {
  [ACTION_NONE]: 'rgba(230, 60, 60, 0.42)',
  [ACTION_TALK]: 'rgba(240, 80, 220, 0.5)',
  [ACTION_SIGN]: 'rgba(60, 220, 230, 0.5)',
  [ACTION_EVENT]: 'rgba(90, 230, 90, 0.5)',
  [ACTION_ENTER]: 'rgba(240, 220, 60, 0.5)',
  [ACTION_WATER]: 'rgba(70, 110, 240, 0.45)',
  [ACTION_SWAMP]: 'rgba(160, 90, 230, 0.45)',
  [ACTION_LAVA]: 'rgba(240, 140, 40, 0.5)',
  [ACTION_CLIFF]: 'rgba(150, 100, 60, 0.5)',
};

/** L5(z5) region 코드(1..9) → HDTileAction.fromRegion 포팅. */
export function regionToAction(region: number): number | null {
  switch (region) {
    case 1:
      return ACTION_EVENT;
    case 2:
      return ACTION_TALK;
    case 3:
      return ACTION_SIGN;
    case 4:
      return ACTION_ENTER;
    case 5:
      return ACTION_NONE;
    case 6:
      return ACTION_MOVE;
    case 7:
      return ACTION_WATER;
    case 8:
      return ACTION_SWAMP;
    case 9:
      return ACTION_LAVA;
    case 10:
      return ACTION_NONE; // 개구부(창살·카운터·창문): 이동 막힘, 시선·대화 통과
    default:
      return null;
  }
}

/** HDTileAction.region 포팅. cliff 는 강제 region 코드가 없다(0). */
export function actionToRegion(action: number): number {
  switch (action) {
    case ACTION_EVENT:
      return 1;
    case ACTION_TALK:
      return 2;
    case ACTION_SIGN:
      return 3;
    case ACTION_ENTER:
      return 4;
    case ACTION_NONE:
      return 5;
    case ACTION_MOVE:
      return 6;
    case ACTION_WATER:
      return 7;
    case ACTION_SWAMP:
      return 8;
    case ACTION_LAVA:
      return 9;
    default:
      return 0;
  }
}

export interface RegionPreset {
  region: number;
  name: string;
  labelKo: string;
  color: string;
}

/** L5 행동 오버라이드 팔레트/가이드용 표준 목록 (0~9). */
export const REGION_PRESETS: RegionPreset[] = [
  { region: 0, name: 'AUTO', labelKo: '자동 (타일 그림 따름)', color: '#8b93a8' },
  { region: 1, name: 'EVENT', labelKo: '이벤트 (밟으면 발동)', color: '#5ae65a' },
  { region: 2, name: 'TALK', labelKo: '대화 (NPC)', color: '#f050dc' },
  { region: 3, name: 'SIGN', labelKo: '푯말', color: '#3cdce6' },
  { region: 4, name: 'ENTER', labelKo: '입구 (부딪히면 발동)', color: '#f0dc3c' },
  { region: 5, name: 'BLOCK', labelKo: '막힘 (벽/장애물)', color: '#e63c3c' },
  { region: 6, name: 'MOVE', labelKo: '통행 (일반 바닥)', color: '#78c878' },
  { region: 7, name: 'WATER', labelKo: '물', color: '#466ef0' },
  { region: 8, name: 'SWAMP', labelKo: '늪', color: '#a05ae6' },
  { region: 9, name: 'LAVA', labelKo: '용암', color: '#f08c28' },
  { region: 10, name: 'OPENING', labelKo: '개구부 (이동 막힘 · 시선·대화 통과)', color: '#50e0ff' },
];

/**
 * AI 가 보낸 액션 문자열을 해석한다 (대소문자 무관, 흔한 동의어 허용).
 * 'AUTO' | 'CLEAR' 는 오버라이드 해제('AUTO'), 나머지는 ACTION_* 정수, 모르면 null.
 */
export function parseActionName(raw: string): number | 'AUTO' | null {
  const s = raw.trim().toUpperCase();
  if (s === 'AUTO' || s === 'CLEAR' || s === 'DEFAULT') return 'AUTO';
  if (s === 'BLOCK' || s === 'NONE' || s === 'WALL' || s === 'SOLID') return ACTION_NONE;
  if (s === 'MOVE' || s === 'WALK' || s === 'FLOOR' || s === 'PASSABLE') return ACTION_MOVE;
  if (s === 'TALK' || s === 'NPC') return ACTION_TALK;
  if (s === 'SIGN' || s === 'SIGNBOARD') return ACTION_SIGN;
  if (s === 'ENTER' || s === 'ENTRANCE' || s === 'DOOR') return ACTION_ENTER;
  if (s === 'EVENT' || s === 'TRIGGER') return ACTION_EVENT;
  if (s === 'WATER') return ACTION_WATER;
  if (s === 'SWAMP') return ACTION_SWAMP;
  if (s === 'LAVA') return ACTION_LAVA;
  if (s === 'CLIFF') return ACTION_CLIFF;
  return null;
}

/**
 * HDTileProperties._getTileAction — A5 인덱스 기준.
 * Lore_A5 의 모든 페이지(128칸 단위)는 같은 띠 배치를 공유하므로 `ixTile % 128` 로 판정한다.
 */
export function tileAction(ixTile: number): number {
  const local = ((ixTile % A5_PAGE) + A5_PAGE) % A5_PAGE;
  if (local < 56) return ACTION_MOVE;
  if (local < 60) return ACTION_WATER;
  if (local < 62) return ACTION_SWAMP;
  if (local < 64) return ACTION_LAVA;
  if (local < 70) return ACTION_ENTER;
  if (local < 72) return ACTION_CLIFF;
  return ACTION_NONE; // 72..127 BLOCK
}

/** HDTileProperties._getObjectAction — B 타일 ID 기준. */
export function objectAction(ixObj: number): number {
  if (ixObj <= 0) return ACTION_MOVE;
  if (ixObj < 64) return ACTION_NONE; // BLOCK
  if (ixObj < 88) return ACTION_MOVE;
  if (ixObj < 96) return ACTION_MOVE; // 애니메이션 오브젝트
  if (ixObj < 112) return ACTION_NONE; // BLOCK
  if (ixObj < 124) return ACTION_SIGN;
  if (ixObj < 128) return ACTION_ENTER;
  if (ixObj < 144) return ACTION_TALK; // NPC 류
  return ACTION_MOVE;
}

/**
 * HDTileProperties.bandAction 포팅:
 * 오버라이드(region / events[])가 없을 때 순수 그래픽 레이어(objUpper → objLower → ground)로
 * 결정되는 기본 액션. L1(decor)은 통행 판정에 관여하지 않는다.
 */
export function bandAction(rawGround: number, ixObj0: number, ixObj1: number): number {
  const top = objectAction(ixObj1);
  if (top !== ACTION_MOVE) return top;
  const lower = objectAction(ixObj0);
  if (lower !== ACTION_MOVE) return lower;
  return tileAction(a5Index(rawGround));
}

/**
 * HDTileProperties.getUnitAction + HDMapLoader 포팅:
 * 우선순위: events[](EVENT/TALK/SIGN/ENTER) > L5 region(1..9) > objUpper(L3) > objLower(L2) > ground(L0).
 */
export function unitAction(
  rawGround: number,
  ixObj0: number,
  ixObj1: number,
  region: number,
  eventType: string | null,
): number {
  if (eventType === 'EVENT') return ACTION_EVENT;
  if (eventType === 'TALK') return ACTION_TALK;
  if (eventType === 'SIGN') return ACTION_SIGN;
  if (eventType === 'ENTER') return ACTION_ENTER;

  const override = regionToAction(region);
  if (override !== null) return override;

  return bandAction(rawGround, ixObj0, ixObj1);
}

/**
 * HDTileProperties.setUnitAction 포팅:
 * 그래픽 밴드의 기본 액션이 이미 desiredAction 과 같으면 0(오버라이드 불필요),
 * 다르면 해당 액션의 region 코드(1..9)를 돌려준다.
 */
export function regionForAction(
  rawGround: number,
  ixObj0: number,
  ixObj1: number,
  desiredAction: number,
): number {
  if (bandAction(rawGround, ixObj0, ixObj1) === desiredAction) return 0;
  return actionToRegion(desiredAction);
}
