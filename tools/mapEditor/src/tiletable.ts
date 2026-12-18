// lore2026_app 의 TileTable (`assets/maps/tiletable.json`) 해석·역산 모듈.
// 브라우저 UI(원작 타일 0~55 스탬프 팔레트)와 Node 서버(AI API `layer: "tile"`)가 공유한다.
// DOM 의존 없음.

import { getTile, setTile, type MvMap } from './mvmap.ts';
import {
  A5_BASE,
  ACTION_ENTER,
  ACTION_EVENT,
  ACTION_LABELS_KO,
  ACTION_LAVA,
  ACTION_MOVE,
  ACTION_NAMES,
  ACTION_NONE,
  ACTION_SIGN,
  ACTION_SWAMP,
  ACTION_TALK,
  ACTION_WATER,
  a5Index,
  regionForAction,
  unitAction,
} from './rules.ts';

export const LORE_TILE_COUNT = 56; // 원작 타일 번호 0..55

export type LoreMapType = 'town' | 'keep' | 'ground' | 'den';

export interface RawTileEntry {
  a5: number;
  decor: number;
  obj0: number;
  obj1: number;
  action: string;
  actor?: number;
}

export interface RawMapTileMeta {
  episode: number;
  key: string;
  type: LoreMapType;
  default: number;
  tiles: Record<string, RawTileEntry>;
}

export interface TileTableJson {
  version?: number;
  pageSize?: number;
  darkTile?: number;
  regions?: Record<string, number>;
  episodes: Record<string, Record<string, (RawTileEntry | null)[]>>;
  maps: Record<string, RawMapTileMeta>;
}

export interface FallbackMapMeta {
  episode: number;
  type: LoreMapType;
  defaultTile: number;
}

export interface ResolvedLoreTile {
  tile: number;
  a5: number;
  decor: number;
  obj0: number;
  obj1: number;
  actionCode: number;
  actionName: string;
  labelKo: string;
  region: number;
  isDefault: boolean;
  isHiddenEvent: boolean;
}

const TABLE_ACTION_TO_CODE: Record<string, number> = {
  none: ACTION_NONE,
  move: ACTION_MOVE,
  talk: ACTION_TALK,
  sign: ACTION_SIGN,
  enter: ACTION_ENTER,
  event: ACTION_EVENT,
  water: ACTION_WATER,
  swamp: ACTION_SWAMP,
  lava: ACTION_LAVA,
};

const SOLID_RAW: RawTileEntry = {
  a5: 0,
  decor: 0,
  obj0: 0,
  obj1: 0,
  action: 'none',
};

/** 맵 유형별 권장 기본 바닥 타일 번호 (신규 맵 생성 시 기본값). */
export function defaultTileForType(type: LoreMapType): number {
  switch (type) {
    case 'town':
      return 44;
    case 'keep':
      return 43;
    case 'ground':
      return 41;
    case 'den':
      return 44;
  }
}

function metaOf(
  table: TileTableJson | null,
  mapName: string | null,
  fallback?: FallbackMapMeta | null,
): { episode: number; type: LoreMapType; defaultTile: number; overrides: Record<string, RawTileEntry> } | null {
  if (!table) return null;
  if (mapName && table.maps[mapName]) {
    const m = table.maps[mapName];
    return {
      episode: m.episode,
      type: m.type,
      defaultTile: m.default ?? 0,
      overrides: m.tiles ?? {},
    };
  }
  if (fallback && fallback.episode >= 1 && fallback.episode <= 3) {
    return {
      episode: fallback.episode,
      type: fallback.type,
      defaultTile: fallback.defaultTile,
      overrides: {},
    };
  }
  return null;
}

function lookupRaw(
  table: TileTableJson,
  meta: { episode: number; type: LoreMapType; overrides: Record<string, RawTileEntry> },
  tile: number,
): RawTileEntry | null {
  const own = meta.overrides[String(tile)];
  if (own) return own;
  const row = table.episodes[String(meta.episode)]?.[meta.type];
  if (!row || tile <= 0 || tile >= row.length) return null;
  return row[tile] ?? null;
}

function toResolved(tile: number, raw: RawTileEntry, actionCode: number, defaultTile: number): ResolvedLoreTile {
  const rawGround = A5_BASE + raw.a5;
  const region = regionForAction(rawGround, raw.obj0, raw.obj1, actionCode);
  const actionName = ACTION_NAMES[actionCode] ?? 'BLOCK';
  const baseLabel = ACTION_LABELS_KO[actionCode] ?? actionName;
  let labelKo = baseLabel;
  if (tile === 0) labelKo = '숨은 이벤트 (기본 바닥 그림)';
  else if (tile === defaultTile) labelKo = `${baseLabel} · 기본 바닥`;
  return {
    tile,
    a5: raw.a5,
    decor: raw.decor ?? 0,
    obj0: raw.obj0 ?? 0,
    obj1: raw.obj1 ?? 0,
    actionCode,
    actionName,
    labelKo,
    region,
    isDefault: tile === defaultTile && tile !== 0,
    isHiddenEvent: tile === 0,
  };
}

/**
 * 특정 맵의 원작 타일 번호(0~55)를 레이어 묶음으로 해석한다 (`TileTable._resolve` 포팅).
 * - 0번: 그 맵의 기본 바닥 그림 + EVENT 행동(region=1).
 * - 그 맵/유형에서 쓰이지 않는 번호면 null 을 반환한다 (`strict=false` 면 solid 반환).
 */
export function resolveLoreTile(
  table: TileTableJson | null,
  mapName: string | null,
  tile: number,
  fallback?: FallbackMapMeta | null,
  strict = true,
): ResolvedLoreTile | null {
  if (!Number.isInteger(tile) || tile < 0 || tile >= LORE_TILE_COUNT) return null;
  const meta = metaOf(table, mapName, fallback);
  if (!table || !meta) return null;

  if (tile === 0) {
    const base =
      meta.defaultTile > 0 && meta.defaultTile < LORE_TILE_COUNT
        ? lookupRaw(table, meta, meta.defaultTile)
        : null;
    const raw = base ?? SOLID_RAW;
    return toResolved(0, raw, ACTION_EVENT, meta.defaultTile);
  }

  const raw = lookupRaw(table, meta, tile);
  if (!raw) {
    return strict ? null : toResolved(tile, SOLID_RAW, ACTION_NONE, meta.defaultTile);
  }
  const code = TABLE_ACTION_TO_CODE[raw.action] ?? ACTION_NONE;
  return toResolved(tile, raw, code, meta.defaultTile);
}

/** 해당 맵에서 사용 가능한 모든 원작 타일(0..55 중 정의된 항목) 목록을 반환한다. */
export function listMapLoreTiles(
  table: TileTableJson | null,
  mapName: string | null,
  fallback?: FallbackMapMeta | null,
): ResolvedLoreTile[] {
  const out: ResolvedLoreTile[] = [];
  for (let t = 0; t < LORE_TILE_COUNT; t++) {
    const r = resolveLoreTile(table, mapName, t, fallback, true);
    if (r) out.push(r);
  }
  return out;
}

/** 해석된 원작 타일을 맵의 (x, y) 칸(z0, z1, z2, z3, z5)에 기록한다. z4(shadow)는 보존한다. */
export function applyLoreTileToMap(map: MvMap, x: number, y: number, entry: ResolvedLoreTile): boolean {
  if (x < 0 || y < 0 || x >= map.width || y >= map.height) return false;
  const next0 = A5_BASE + entry.a5;
  const next1 = entry.decor;
  const next2 = entry.obj0;
  const next3 = entry.obj1;
  const next5 = entry.region;

  const changed =
    getTile(map, 0, x, y) !== next0 ||
    getTile(map, 1, x, y) !== next1 ||
    getTile(map, 2, x, y) !== next2 ||
    getTile(map, 3, x, y) !== next3 ||
    getTile(map, 5, x, y) !== next5;

  if (changed) {
    setTile(map, 0, x, y, next0);
    setTile(map, 1, x, y, next1);
    setTile(map, 2, x, y, next2);
    setTile(map, 3, x, y, next3);
    setTile(map, 5, x, y, next5);
  }
  return changed;
}

/**
 * 맵의 (x, y) 칸에 지금 깔린 원작 타일 번호(0..55)를 역산한다 (`TileTable.numberOf` 포팅).
 * - 바닥 그림(a5) · obj0 · obj1 · 최종 액션이 모두 일치하는 가장 작은 번호를 반환.
 * - 바닥 장식(L1 decor)은 비교하지 않는다 (`tile_table.dart` 와 동일).
 * - 일치하는 원작 타일이 없으면 -1 (레이어를 개별로 조합한 커스텀 칸).
 */
export function decodeLoreTileAt(
  table: TileTableJson | null,
  map: MvMap,
  x: number,
  y: number,
  mapName: string | null,
  eventType: string | null = null,
  fallback?: FallbackMapMeta | null,
  precomputedPalette?: ResolvedLoreTile[],
): number {
  const palette = precomputedPalette ?? listMapLoreTiles(table, mapName, fallback);
  if (palette.length === 0) return -1;
  const raw0 = getTile(map, 0, x, y);
  const a5 = a5Index(raw0);
  const obj0 = getTile(map, 2, x, y);
  const obj1 = getTile(map, 3, x, y);
  const reg = getTile(map, 5, x, y);
  const act = unitAction(raw0, obj0, obj1, reg, eventType);

  for (const e of palette) {
    if (a5 === e.a5 && obj0 === e.obj0 && obj1 === e.obj1 && act === e.actionCode) {
      return e.tile;
    }
  }
  return -1;
}
