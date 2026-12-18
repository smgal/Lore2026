import type { MvMap } from './mvmap';
import type { LoreMapType, TileTableJson } from './tiletable';

export interface MapListEntry {
  file: string;
  width: number;
  height: number;
  displayName: string;
  eventCount: number;
}

export interface MapInfoEntry {
  id: number;
  name: string;
  json?: string;
  cm2?: string;
  episode?: number;
  key?: string;
  title?: string;
  type?: LoreMapType;
  default?: number;
  [k: string]: unknown;
}

export interface MapsResponse {
  assetsDir: string;
  maps: MapListEntry[];
  mapInfos: (MapInfoEntry | null)[];
  tileTable: TileTableJson | null;
}

export interface CreateMapPayload {
  episode: number;
  key: string;
  type: LoreMapType;
  title: string;
  width: number;
  height: number;
  defaultTile?: number;
  createCm2?: boolean;
}

export interface CreateMapResult {
  ok: boolean;
  file: string;
  rev: string;
  registered: MapInfoEntry | null;
  cm2Created: string | null;
}

export async function fetchMapList(): Promise<MapsResponse> {
  const res = await fetch('/api/maps');
  if (!res.ok) throw new Error(`목록 조회 실패: ${res.status}`);
  return res.json();
}

export async function fetchMap(file: string): Promise<{ map: MvMap; rev: string }> {
  const res = await fetch(`/api/map?file=${encodeURIComponent(file)}`);
  if (!res.ok) throw new Error(`맵 로드 실패(${file}): ${res.status}`);
  return { map: await res.json(), rev: res.headers.get('X-Map-Rev') ?? '' };
}

export async function fetchRev(file: string): Promise<string> {
  const res = await fetch(`/api/map/rev?file=${encodeURIComponent(file)}`);
  if (!res.ok) throw new Error(`rev 조회 실패(${file}): ${res.status}`);
  return (await res.json()).rev ?? '';
}

export async function createNewMap(payload: CreateMapPayload): Promise<CreateMapResult> {
  const res = await fetch('/api/ai/maps', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify({
      ...payload,
      displayName: payload.title,
    }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const msg = data?.error ? `${data.error}${data.hint ? `\n(${data.hint})` : ''}` : `HTTP ${res.status}`;
    throw new Error(msg);
  }
  return data as CreateMapResult;
}

/** 저장 시점에 파일이 외부(AI API 등)에서 변경돼 있으면 던져진다. */
export class SaveConflictError extends Error {
  constructor(public currentRev: string) {
    super('파일이 외부에서 변경됨');
  }
}

/** 저장하고 새 rev 를 반환. rev 불일치면 SaveConflictError. */
export async function saveMap(
  file: string,
  body: string,
  rev: string,
  force = false,
): Promise<string> {
  const params = new URLSearchParams({ file });
  if (rev) params.set('rev', rev);
  if (force) params.set('force', '1');
  const res = await fetch(`/api/map?${params}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body,
  });
  if (res.status === 409) {
    const detail = await res.json().catch(() => ({ currentRev: '' }));
    throw new SaveConflictError(detail.currentRev ?? '');
  }
  if (!res.ok) {
    const detail = await res.text().catch(() => '');
    throw new Error(`저장 실패(${file}): ${res.status} ${detail}`);
  }
  return (await res.json()).rev ?? '';
}

export function infoToFile(info: MapInfoEntry): string {
  return typeof info.json === 'string' && info.json.length > 0
    ? info.json
    : `Map${String(info.id).padStart(3, '0')}.json`;
}

/**
 * MapInfos.json 의 항목을 파일명 기준으로 색인한다.
 */
export function resolveMapInfosByFile(infos: (MapInfoEntry | null)[]): Map<string, MapInfoEntry> {
  const byFile = new Map<string, MapInfoEntry>();
  for (const info of infos) {
    if (!info || typeof info.name !== 'string') continue;
    byFile.set(infoToFile(info), info);
  }
  return byFile;
}
