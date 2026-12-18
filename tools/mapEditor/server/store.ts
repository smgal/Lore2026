// assets 디렉토리에 대한 파일 IO. 모든 저장은 MV 직렬화 규칙(serializeMv)을 거쳐
// RPG Maker MV + Lore2026 포맷을 그대로 유지한다.
import fs from 'node:fs';
import path from 'node:path';
import { normalizeData, serializeMv, type MvMap } from '../src/mvmap.ts';
import { DEFAULT_A5_COUNT, a5CountFromSize } from '../src/rules.ts';
import type { LoreMapType, TileTableJson } from '../src/tiletable.ts';

export interface Store {
  assetsDir: string;
  mapsDir: string;
  imagesDir: string;
}

export function createStore(assetsDir: string): Store {
  return {
    assetsDir,
    mapsDir: path.join(assetsDir, 'maps'),
    imagesDir: path.join(assetsDir, 'images'),
  };
}

export function safeJoin(dir: string, name: string): string | null {
  if (!name || name.includes('/') || name.includes('\\') || name.includes('..')) return null;
  const p = path.join(dir, name);
  if (!p.startsWith(dir + path.sep)) return null;
  return p;
}

export function mapPath(store: Store, file: string): string | null {
  if (!file.endsWith('.json')) return null;
  if (file === 'MapInfos.json' || file === 'tiletable.json') return null;
  return safeJoin(store.mapsDir, file);
}

/** 파일 버전 — mtime(ms) 문자열. 충돌 감지에 쓴다. */
export function revOf(p: string): string {
  return String(fs.statSync(p).mtimeMs);
}

// ── Lore_A5.png 동적 타일 개수 조회 (PNG IHDR 24바이트 헤더 캐시) ─────

const a5SizeCache = new Map<string, { mtimeMs: number; count: number }>();

export function getA5Count(store: Store): number {
  const p = path.join(store.imagesDir, 'Lore_A5.png');
  if (!fs.existsSync(p)) return DEFAULT_A5_COUNT;
  try {
    const st = fs.statSync(p);
    const cached = a5SizeCache.get(p);
    if (cached && cached.mtimeMs === st.mtimeMs) return cached.count;
    const fd = fs.openSync(p, 'r');
    const hdr = Buffer.alloc(24);
    try {
      fs.readSync(fd, hdr, 0, 24, 0);
    } finally {
      fs.closeSync(fd);
    }
    // PNG signature (8B) + IHDR length/type (8B) + width (4B BE) + height (4B BE)
    if (hdr[0] === 0x89 && hdr[1] === 0x50 && hdr[2] === 0x4e && hdr[3] === 0x47) {
      const width = hdr.readUInt32BE(16);
      const height = hdr.readUInt32BE(20);
      const count = a5CountFromSize(width, height);
      a5SizeCache.set(p, { mtimeMs: st.mtimeMs, count });
      return count;
    }
  } catch {
    // 헤더 읽기 실패 시 기본값 사용
  }
  return DEFAULT_A5_COUNT;
}

// ── MapInfos.json / tiletable.json ──────────────────────────────────

export interface LoreMapInfoRecord {
  id: number;
  expanded?: boolean;
  name: string;
  order?: number;
  parentId?: number;
  scrollX?: number;
  scrollY?: number;
  json?: string;
  cm2?: string;
  episode?: number;
  key?: string;
  title?: string;
  type?: LoreMapType;
  default?: number;
  encounter?: boolean;
  moonlight?: boolean;
  start?: [number, number];
  exit?: { map: string; x: number; y: number };
  enter?: { map: string; x: number; y: number };
  [k: string]: unknown;
}

export function infoFileName(info: LoreMapInfoRecord): string {
  return typeof info.json === 'string' && info.json.length > 0
    ? info.json
    : `Map${String(info.id).padStart(3, '0')}.json`;
}

/** MapInfos.json — 항목당 한 줄 (MV / import_maps.py 저장 형식 그대로). */
export function readMapInfos(store: Store): (LoreMapInfoRecord | null)[] {
  const p = path.join(store.mapsDir, 'MapInfos.json');
  if (!fs.existsSync(p)) return [null];
  try {
    const parsed = JSON.parse(fs.readFileSync(p, 'utf-8'));
    return Array.isArray(parsed) ? parsed : [null];
  } catch (e) {
    throw new StoreError(
      500,
      `MapInfos.json JSON 손상 (${e instanceof Error ? e.message : String(e)})`,
      '파일을 직접 열어 고치거나 git 으로 되돌릴 것',
    );
  }
}

export function writeMapInfos(store: Store, infos: (LoreMapInfoRecord | null)[]): void {
  const p = path.join(store.mapsDir, 'MapInfos.json');
  const lines = infos.map((e) => (e === null ? 'null' : JSON.stringify(e)));
  const text = '[\n' + lines.join(',\n') + '\n]\n';
  const tmp = p + '.tmp';
  fs.writeFileSync(tmp, text, 'utf-8');
  fs.renameSync(tmp, p);
}

const tileTableCache = new Map<string, { mtimeMs: number; table: TileTableJson }>();

export function readTileTable(store: Store): TileTableJson | null {
  const p = path.join(store.mapsDir, 'tiletable.json');
  if (!fs.existsSync(p)) return null;
  try {
    const st = fs.statSync(p);
    const cached = tileTableCache.get(p);
    if (cached && cached.mtimeMs === st.mtimeMs) return cached.table;
    const table = JSON.parse(fs.readFileSync(p, 'utf-8')) as TileTableJson;
    tileTableCache.set(p, { mtimeMs: st.mtimeMs, table });
    return table;
  } catch (e) {
    throw new StoreError(
      500,
      `tiletable.json JSON 손상 (${e instanceof Error ? e.message : String(e)})`,
      '파일을 직접 열어 고치거나 git 으로 되돌릴 것',
    );
  }
}

export function writeTileTable(store: Store, table: TileTableJson): void {
  const p = path.join(store.mapsDir, 'tiletable.json');
  const tmp = p + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(table), 'utf-8');
  fs.renameSync(tmp, p);
  tileTableCache.delete(p);
}

export interface ResolvedMapTarget {
  file: string;
  info: LoreMapInfoRecord | null;
}

/**
 * 파일명("Map005.json") 또는 논리 맵 이름("E1_Lava" / "E1_Lava.json")을 모두 받아
 * 실제 맵 파일명과 MapInfos 메타데이터로 해석한다.
 * 저비용 AI 가 MapInfos 조회 단계를 건너뛰고 바로 `E1_Lava` 로 호출해도 동작하게 한다.
 */
export function resolveMapTarget(store: Store, fileOrName: string): ResolvedMapTarget {
  const trimmed = fileOrName.trim();
  if (!trimmed || trimmed.includes('/') || trimmed.includes('\\') || trimmed.includes('..')) {
    throw new StoreError(
      400,
      `잘못된 맵 지정: ${fileOrName}`,
      '파일 이름(예: "Map005.json") 또는 논리 맵 이름(예: "E1_Lava")으로 지정',
    );
  }
  const infos = readMapInfos(store);

  // 1) 실제 파일이 디스크에 존재하는 경우 (예: "Map005.json")
  const candidateFile = trimmed.endsWith('.json') ? trimmed : `${trimmed}.json`;
  const directPath = mapPath(store, candidateFile);
  if (directPath && fs.existsSync(directPath)) {
    const matched = infos.find((e) => e !== null && infoFileName(e) === candidateFile) ?? null;
    return { file: candidateFile, info: matched };
  }

  // 2) MapInfos.json 의 논리 이름(예: "E1_Lava" 또는 "E1_Lava.json")으로 검색
  const logical = trimmed.endsWith('.json') ? trimmed.slice(0, -5) : trimmed;
  const exact = infos.find((e) => e !== null && e.name === logical);
  const ci =
    exact ??
    infos.find((e) => e !== null && typeof e.name === 'string' && e.name.toLowerCase() === logical.toLowerCase());
  if (ci) {
    return { file: infoFileName(ci), info: ci };
  }

  // 3) 둘 다 없으면 명확한 404 안내
  if (!trimmed.endsWith('.json')) {
    throw new StoreError(
      404,
      `맵을 찾을 수 없음: ${fileOrName}`,
      'GET /api/ai/maps 로 파일명("Map005.json") 또는 맵 이름("E1_Lava")을 확인할 것',
    );
  }
  return { file: trimmed, info: null };
}

export interface LoadedMap {
  file: string;
  info: LoreMapInfoRecord | null;
  map: MvMap;
  rev: string;
  path: string;
}

export function readMapFile(store: Store, fileOrName: string): LoadedMap {
  const { file, info } = resolveMapTarget(store, fileOrName);
  const p = mapPath(store, file);
  if (!p) throw new StoreError(400, `잘못된 파일 이름: ${file}`, '파일 이름만 (경로 없이) .json 으로 지정');
  if (!fs.existsSync(p)) {
    throw new StoreError(404, `맵 파일 없음: ${file}`, 'GET /api/ai/maps 로 존재하는 파일 확인');
  }
  let map: MvMap;
  try {
    map = JSON.parse(fs.readFileSync(p, 'utf-8')) as MvMap;
  } catch (e) {
    throw new StoreError(
      500,
      `맵 파일 JSON 손상: ${file} (${e instanceof Error ? e.message : String(e)})`,
      '파일을 직접 열어 고치거나 git 으로 되돌릴 것',
    );
  }
  if (typeof map.width !== 'number' || !Array.isArray(map.data)) {
    throw new StoreError(400, `맵 형식이 아님: ${file}`, 'width/data 필드가 있는 RPG Maker MV 맵 JSON 이어야 함');
  }
  if (!Array.isArray(map.events)) map.events = [];
  normalizeData(map);
  return { file, info, map, rev: revOf(p), path: p };
}

/** MV 직렬화로 저장하고 새 rev 를 반환. */
export function writeMapFile(store: Store, file: string, map: MvMap): string {
  const p = mapPath(store, file);
  if (!p) throw new StoreError(400, `잘못된 파일 이름: ${file}`);
  const tmp = p + '.tmp';
  fs.writeFileSync(tmp, serializeMv(map), 'utf-8');
  fs.renameSync(tmp, p);
  return revOf(p);
}

export interface LoreSummaryMeta {
  id: number;
  name: string;
  episode: number | null;
  key: string | null;
  title: string | null;
  type: LoreMapType | null;
  defaultTile: number | null;
  cm2: string | null;
}

export function toLoreSummaryMeta(info: LoreMapInfoRecord | null): LoreSummaryMeta | null {
  if (!info) return null;
  return {
    id: info.id,
    name: info.name,
    episode: typeof info.episode === 'number' ? info.episode : null,
    key: typeof info.key === 'string' ? info.key : null,
    title: typeof info.title === 'string' ? info.title : null,
    type: (info.type as LoreMapType | undefined) ?? null,
    defaultTile: typeof info.default === 'number' ? info.default : null,
    cm2: typeof info.cm2 === 'string' ? info.cm2 : null,
  };
}

export interface MapListItem {
  file: string;
  width: number;
  height: number;
  displayName: string;
  eventCount: number;
  rev: string;
  lore: LoreSummaryMeta | null;
}

export function listMapFiles(store: Store): { maps: MapListItem[]; mapInfos: (LoreMapInfoRecord | null)[] } {
  const files = fs.existsSync(store.mapsDir)
    ? fs
        .readdirSync(store.mapsDir)
        .filter((f) => f.endsWith('.json') && f !== 'MapInfos.json' && f !== 'tiletable.json')
        .sort()
    : [];
  const mapInfos = fs.existsSync(path.join(store.mapsDir, 'MapInfos.json')) ? readMapInfos(store) : [];
  const infoByFile = new Map<string, LoreMapInfoRecord>();
  for (const e of mapInfos) {
    if (e) infoByFile.set(infoFileName(e), e);
  }

  const maps: MapListItem[] = [];
  for (const f of files) {
    const p = path.join(store.mapsDir, f);
    let parsed: Record<string, unknown>;
    try {
      parsed = JSON.parse(fs.readFileSync(p, 'utf-8')) as Record<string, unknown>;
    } catch {
      continue;
    }
    if (parsed && typeof parsed.width === 'number' && Array.isArray(parsed.data)) {
      maps.push({
        file: f,
        width: parsed.width,
        height: Number(parsed.height) || 0,
        displayName: typeof parsed.displayName === 'string' ? parsed.displayName : '',
        eventCount: Array.isArray(parsed.events) ? parsed.events.filter(Boolean).length : 0,
        rev: revOf(p),
        lore: toLoreSummaryMeta(infoByFile.get(f) ?? null),
      });
    }
  }
  return { maps, mapInfos };
}

/**
 * 브라우저 에디터가 "지금 열고 있는 맵" 추적.
 * UI 는 열려 있는 동안 2초마다 /api/map/rev 를 폴링하므로, 마지막 폴링 파일이
 * 곧 현재 맵이다. AI 는 GET /api/ai/current 로 조회한다.
 */
export const uiCurrent: { file: string | null; at: number } = { file: null, at: 0 };

export function touchUiCurrent(file: string): void {
  uiCurrent.file = file;
  uiCurrent.at = Date.now();
}

export class StoreError extends Error {
  status: number;
  hint?: string;

  constructor(status: number, message: string, hint?: string) {
    super(message);
    this.status = status;
    this.hint = hint;
  }
}
