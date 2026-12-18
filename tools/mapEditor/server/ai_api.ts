// AI 도구(MCP·에이전트·저비용 LLM)용 시맨틱 REST API.
// 사람 UI 용 저수준 API(/api/map)와 달리 원작 타일 번호(0~55)·레이어 이름·액션 이름 단위로 동작하며,
// 모든 응답이 JSON(미리보기는 PNG)이다. 전체 사용법은 GET /api/ai (AI_GUIDE.md) 가 기술한다.
import fs from 'node:fs';
import path from 'node:path';
import type { IncomingMessage, ServerResponse } from 'node:http';
import {
  NUM_LAYERS,
  dialogLinesOf,
  eventActionGrid,
  eventTypeOf,
  getTile,
  newEvent,
  nextEventId,
  placeEvent,
  resizeMap,
  setDialogLines,
  setTile,
  type MvEvent,
  type MvMap,
} from '../src/mvmap.ts';
import {
  A5_BASE,
  A5_PAGE,
  ACTION_NAMES,
  REGION_PRESETS,
  a5Index,
  actionToRegion,
  objectAction,
  parseActionName,
  regionForAction,
  regionToAction,
  tileAction,
  unitAction,
} from '../src/rules.ts';
import {
  LORE_TILE_COUNT,
  applyLoreTileToMap,
  decodeLoreTileAt,
  defaultTileForType,
  listMapLoreTiles,
  resolveLoreTile,
  type FallbackMapMeta,
  type LoreMapType,
  type ResolvedLoreTile,
  type TileTableJson,
} from '../src/tiletable.ts';
import { renderPaletteSheet, renderPreview, renderTile } from './preview.ts';
import {
  StoreError,
  getA5Count,
  infoFileName,
  listMapFiles,
  mapPath,
  readMapFile,
  readMapInfos,
  readTileTable,
  toLoreSummaryMeta,
  uiCurrent,
  writeMapFile,
  writeMapInfos,
  writeTileTable,
  type LoreMapInfoRecord,
  type Store,
} from './store.ts';
import { readJsonBody, sendError, sendJson } from './util.ts';

// ── 레이어 이름 ↔ z 매핑 (`tile` 의사 레이어 = -1) ─────────────────────

const LAYER_NAMES: Record<string, number> = {
  tile: -1, // 원작 타일 번호(0..55) 통합 레이어 (z0,z1,z2,z3,z5 동시 처리)
  ground: 0,
  decor: 1,
  ground2: 1, // 하위 호환 별칭
  objLower: 2,
  objUpper: 3,
  shadow: 4,
  light: 4, // 별칭
  region: 5,
  action: 5, // 별칭
};

const LAYER_LIST =
  'tile(원작 0~55 통합), ground(0), decor|ground2(1), objLower(2), objUpper(3), shadow|light(4), region|action(5)';

function parseLayer(v: string | null): number {
  if (v === null || v.trim() === '') {
    throw new StoreError(400, 'layer 파라미터 필요', `사용 가능: ${LAYER_LIST}`);
  }
  const trimmed = v.trim();
  if (Object.prototype.hasOwnProperty.call(LAYER_NAMES, trimmed)) return LAYER_NAMES[trimmed];
  const z = Number(trimmed);
  if (Number.isInteger(z) && z >= 0 && z < NUM_LAYERS) return z;
  throw new StoreError(400, `알 수 없는 layer: ${v}`, `사용 가능: ${LAYER_LIST}`);
}

/** op 의 layer 필드를 파싱. `tile` 값이 직접 주어졌고 layer 가 생략됐으면 자동으로 `tile`(-1)로 해석. */
function opLayer(op: Record<string, unknown>): number {
  const raw = op.layer;
  if ((raw === undefined || raw === null) && typeof op.tile === 'number') {
    return -1;
  }
  if (typeof raw === 'string') return parseLayer(raw);
  if (typeof raw === 'number') return parseLayer(String(raw));
  throw new StoreError(400, `op 에 layer 없음: ${JSON.stringify(op)}`, `사용 가능: ${LAYER_LIST}`);
}

function opInt(op: Record<string, unknown>, name: string): number {
  const v = Number(op[name]);
  if (!Number.isFinite(v)) {
    throw new StoreError(
      400,
      `op 의 ${name} 이 숫자가 아님: ${JSON.stringify(op[name])}`,
      `${String(op.op ?? 'op')} 에는 정수 ${name} 가 필요`,
    );
  }
  return Math.floor(v);
}

function fallbackMetaFromInfo(info: LoreMapInfoRecord | null): FallbackMapMeta | null {
  if (!info || typeof info.episode !== 'number') return null;
  const type = (info.type as LoreMapType | undefined) ?? 'town';
  const defaultTile = typeof info.default === 'number' ? info.default : defaultTileForType(type);
  return { episode: info.episode, type, defaultTile };
}

function checkRawValue(z: number, v: number, a5Count: number, warnings: string[]): number {
  if (!Number.isInteger(v)) throw new StoreError(400, `타일 값이 정수가 아님: ${v}`);
  if (z === 4 && (v < 0 || v > 15)) throw new StoreError(400, `shadow 값 범위 밖: ${v}`, '0~15 (사분면 비트)');
  if (z === 5 && (v < 0 || v > 255)) {
    throw new StoreError(
      400,
      `region 값 범위 밖: ${v}`,
      '0~10 (0=자동, 1=EVENT, 2=TALK, 3=SIGN, 4=ENTER, 5=BLOCK, 6=MOVE, 7=WATER, 8=SWAMP, 9=LAVA, 10=OPENING)',
    );
  }
  if (z === 5 && v > 10) {
    warnings.push(`region 값 ${v} 는 Lore2026 행동 범위(0~10) 밖이라 게임에서 무시됨(0 과 동일)`);
  }
  if ((z === 1 || z === 2 || z === 3) && (v < 0 || v > 255)) {
    throw new StoreError(400, `B 타일(L${z}) 값 범위 밖: ${v}`, '0~255 (0=지우기)');
  }
  if (z === 0 && v !== 0 && (v < A5_BASE || v >= A5_BASE + a5Count)) {
    warnings.push(
      `지면 raw 값 ${v} 는 현재 Lore_A5 범위(0 또는 ${A5_BASE}~${A5_BASE + a5Count - 1}) 밖 — 게임 렌더가 예상과 다를 수 있음`,
    );
  }
  return v;
}

/** 편집 op 의 값 지정({value} / {a5} / {b} / {action})을 레이어 z(0..5) 원시값으로 해석. */
function resolveLayerValue(
  z: number,
  op: Record<string, unknown>,
  a5Count: number,
  warnings: string[],
): number {
  if (typeof op.action === 'string') {
    if (z !== 5) {
      throw new StoreError(
        400,
        `action 문자열 지정은 region(5) 레이어 또는 setAction op 전용인데 z=${z} 에 사용됨`,
        'layer:"region" 으로 지정하거나 op:"setAction" 을 사용할 것',
      );
    }
    const upperAction = op.action.trim().toUpperCase();
    if (upperAction === 'OPENING' || upperAction === 'PEEK') return 10;
    const parsed = parseActionName(op.action);
    if (parsed === null) {
      throw new StoreError(
        400,
        `알 수 없는 action 이름: ${op.action}`,
        '사용 가능: AUTO | EVENT | TALK | SIGN | ENTER | BLOCK | MOVE | WATER | SWAMP | LAVA | OPENING',
      );
    }
    if (parsed === 'AUTO') return 0;
    const reg = actionToRegion(parsed);
    if (reg === 0) {
      throw new StoreError(400, `${op.action} 은 region 오버라이드 코드가 없음`, 'AUTO | EVENT | TALK | SIGN | ENTER | BLOCK | MOVE | WATER | SWAMP | LAVA | OPENING 중 선택');
    }
    return reg;
  }

  if (typeof op.a5 === 'number') {
    if (z !== 0) {
      throw new StoreError(
        400,
        `a5 값은 ground(0) 레이어 전용인데 z=${z} 에 사용됨`,
        z >= 1 && z <= 3 ? 'decor/objLower/objUpper 레이어는 b 를 쓸 것' : 'shadow/region 레이어는 value(또는 action)를 쓸 것',
      );
    }
    if (!Number.isInteger(op.a5) || op.a5 < 0 || op.a5 >= a5Count) {
      throw new StoreError(400, `a5 인덱스 범위 밖: ${op.a5}`, `0~${a5Count - 1} 정수`);
    }
    return A5_BASE + (op.a5 as number);
  }

  if (typeof op.b === 'number') {
    if (z !== 1 && z !== 2 && z !== 3) {
      throw new StoreError(
        400,
        `b 값은 decor(1)/objLower(2)/objUpper(3) 레이어 전용인데 z=${z} 에 사용됨`,
        z === 0 ? 'ground 레이어는 a5 를 쓸 것' : 'shadow/region 레이어는 value 를 쓸 것',
      );
    }
    if (!Number.isInteger(op.b) || op.b < 0 || op.b > 255) {
      throw new StoreError(400, `b 타일 id 범위 밖: ${op.b}`, '0~255 정수 (0=지우기)');
    }
    if (op.b >= 240) {
      warnings.push(`B 타일 ${op.b} 는 야간 그림자 오버레이 예약 구간(240~255)임`);
    }
    return op.b as number;
  }

  if (typeof op.value === 'number') {
    return checkRawValue(z, op.value as number, a5Count, warnings);
  }

  throw new StoreError(
    400,
    `op 에 값 지정 없음: ${JSON.stringify(op)}`,
    z === 0 ? 'a5 또는 value 필요' : z <= 3 ? 'b 또는 value 필요' : z === 5 ? 'action 또는 value 필요' : 'value 필요',
  );
}

function requireLoreTileEntry(
  table: TileTableJson | null,
  mapName: string | null,
  fallback: FallbackMapMeta | null,
  tileNum: number,
): ResolvedLoreTile {
  if (!table) {
    throw new StoreError(400, 'tiletable.json 이 없어 원작 타일 번호(tile) 모드를 사용할 수 없음', 'ground/objLower/region 레이어를 직접 편집할 것');
  }
  const valid = listMapLoreTiles(table, mapName, fallback);
  if (valid.length === 0) {
    throw new StoreError(
      400,
      `이 맵(${mapName ?? '미등록'})은 tiletable 정보가 없어 layer:"tile" 을 쓸 수 없음`,
      'MapInfos.json 에 episode/type 을 등록하거나 ground/objLower/region 레이어를 직접 편집할 것',
    );
  }
  const resolved = resolveLoreTile(table, mapName, tileNum, fallback, true);
  if (!resolved) {
    const nums = valid.map((e) => e.tile).join(', ');
    throw new StoreError(
      400,
      `원작 타일 번호 ${tileNum} 은(는) 이 맵(${mapName ?? ''})에 정의되지 않음`,
      `이 맵에서 사용 가능한 tile 번호: ${nums}`,
    );
  }
  return resolved;
}

// ── 이벤트 시맨틱 뷰 ────────────────────────────────────────────────

function eventView(ev: MvEvent): Record<string, unknown> {
  const malformed =
    typeof ev !== 'object' || typeof ev.name !== 'string' || typeof ev.x !== 'number' || typeof ev.y !== 'number';
  return {
    id: ev?.id ?? null,
    name: ev?.name ?? '',
    type: eventTypeOf(ev?.name),
    note: ev?.note ?? '',
    x: ev?.x ?? null,
    y: ev?.y ?? null,
    dialogLines: malformed ? [] : dialogLinesOf(ev),
    hadarEvent: ev?.hadarEvent ?? null,
    ...(malformed ? { malformed: true } : {}),
  };
}

function applyEventFields(map: MvMap, ev: MvEvent, body: Record<string, unknown>): void {
  if (typeof body.name === 'string') ev.name = body.name;
  if (typeof body.note === 'string') ev.note = body.note;
  if (typeof body.x === 'number') {
    if (body.x < 0 || body.x >= map.width) throw new StoreError(400, `x 범위 밖: ${body.x}`, `0~${map.width - 1}`);
    ev.x = Math.floor(body.x as number);
  }
  if (typeof body.y === 'number') {
    if (body.y < 0 || body.y >= map.height) throw new StoreError(400, `y 범위 밖: ${body.y}`, `0~${map.height - 1}`);
    ev.y = Math.floor(body.y as number);
  }
  if (Array.isArray(body.dialogLines)) {
    const lines = (body.dialogLines as unknown[]).filter((l): l is string => typeof l === 'string');
    setDialogLines(ev, lines);
  }
  if ('hadarEvent' in body) {
    const he = body.hadarEvent;
    if (he === null) {
      delete ev.hadarEvent;
    } else if (typeof he === 'object' && typeof (he as Record<string, unknown>).kind === 'string') {
      const rec = he as Record<string, unknown>;
      ev.hadarEvent = {
        kind: rec.kind as string,
        payload:
          typeof rec.payload === 'object' && rec.payload !== null
            ? (rec.payload as Record<string, unknown>)
            : {},
      };
    } else {
      throw new StoreError(
        400,
        'hadarEvent 는 null 또는 {kind, payload} 형태',
        '예: {"kind":"warp","payload":{"map":"E1_CastleLore","x":10,"y":20}}',
      );
    }
  }
}

// ── 요청 파라미터 헬퍼 ──────────────────────────────────────────────

function intParam(url: URL, name: string, def: number | null): number {
  const raw = url.searchParams.get(name);
  if (raw === null) {
    if (def === null) throw new StoreError(400, `${name} 파라미터 필요`);
    return def;
  }
  const v = Number(raw);
  if (!Number.isFinite(v)) throw new StoreError(400, `${name} 이 숫자가 아님: ${raw}`);
  return Math.floor(v);
}

function clampRegion(map: MvMap, x: number, y: number, w: number, h: number) {
  if (!Number.isFinite(x) || !Number.isFinite(y) || !Number.isFinite(w) || !Number.isFinite(h)) {
    throw new StoreError(400, `영역 좌표/크기가 숫자가 아님 (x=${x}, y=${y}, w=${w}, h=${h})`);
  }
  const cx = Math.max(0, Math.min(map.width, x));
  const cy = Math.max(0, Math.min(map.height, y));
  const cw = Math.max(0, Math.min(map.width, x + w) - cx);
  const ch = Math.max(0, Math.min(map.height, y + h) - cy);
  return { x: cx, y: cy, w: cw, h: ch };
}

// ── 편집 ops ────────────────────────────────────────────────────────

interface OpResult {
  op: string;
  changed: number;
}

interface EditContext {
  a5Count: number;
  tileTable: TileTableJson | null;
  mapName: string | null;
  fallback: FallbackMapMeta | null;
}

function opTileNum(op: Record<string, unknown>): number {
  const raw = typeof op.tile === 'number' ? op.tile : typeof op.value === 'number' ? op.value : NaN;
  if (!Number.isInteger(raw)) {
    throw new StoreError(
      400,
      `layer:"tile" 편집에는 정수 tile(0~55) 지정이 필요: ${JSON.stringify(op)}`,
      '예: {"op":"set","layer":"tile","x":10,"y":12,"tile":44}',
    );
  }
  return raw;
}

function applyOps(map: MvMap, ops: unknown[], ctx: EditContext, warnings: string[]): OpResult[] {
  const results: OpResult[] = [];
  const palette = listMapLoreTiles(ctx.tileTable, ctx.mapName, ctx.fallback);

  for (const raw of ops) {
    if (typeof raw !== 'object' || raw === null) {
      throw new StoreError(400, `op 이 객체가 아님: ${JSON.stringify(raw)}`);
    }
    const op = raw as Record<string, unknown>;
    const kind = String(op.op ?? '');
    let changed = 0;

    if (kind === 'set') {
      const z = opLayer(op);
      const x = opInt(op, 'x');
      const y = opInt(op, 'y');
      if (x < 0 || y < 0 || x >= map.width || y >= map.height) {
        warnings.push(`set (${x},${y}) 는 맵 밖 — 무시됨`);
      } else if (z === -1) {
        const entry = requireLoreTileEntry(ctx.tileTable, ctx.mapName, ctx.fallback, opTileNum(op));
        if (applyLoreTileToMap(map, x, y, entry)) changed = 1;
      } else {
        const v = resolveLayerValue(z, op, ctx.a5Count, warnings);
        if (getTile(map, z, x, y) !== v) {
          setTile(map, z, x, y, v);
          changed = 1;
        }
      }
    } else if (kind === 'rect') {
      const z = opLayer(op);
      const r = clampRegion(map, opInt(op, 'x'), opInt(op, 'y'), opInt(op, 'w'), opInt(op, 'h'));
      if (r.w === 0 || r.h === 0) {
        warnings.push(`rect (${op.x},${op.y} ${op.w}×${op.h}) 는 맵과 겹치지 않음 — 무시됨`);
      }
      if (z === -1) {
        const entry = requireLoreTileEntry(ctx.tileTable, ctx.mapName, ctx.fallback, opTileNum(op));
        for (let y = r.y; y < r.y + r.h; y++) {
          for (let x = r.x; x < r.x + r.w; x++) {
            if (applyLoreTileToMap(map, x, y, entry)) changed++;
          }
        }
      } else {
        const v = resolveLayerValue(z, op, ctx.a5Count, warnings);
        for (let y = r.y; y < r.y + r.h; y++) {
          for (let x = r.x; x < r.x + r.w; x++) {
            if (getTile(map, z, x, y) !== v) {
              setTile(map, z, x, y, v);
              changed++;
            }
          }
        }
      }
    } else if (kind === 'fill') {
      const z = opLayer(op);
      const x = opInt(op, 'x');
      const y = opInt(op, 'y');
      if (x < 0 || y < 0 || x >= map.width || y >= map.height) {
        warnings.push(`fill (${x},${y}) 는 맵 밖 — 무시됨`);
      } else if (z === -1) {
        const entry = requireLoreTileEntry(ctx.tileTable, ctx.mapName, ctx.fallback, opTileNum(op));
        const evGrid = eventActionGrid(map);
        const startTile = decodeLoreTileAt(
          ctx.tileTable,
          map,
          x,
          y,
          ctx.mapName,
          evGrid.get(y * map.width + x) ?? null,
          ctx.fallback,
          palette,
        );
        // 같은 원작 타일 번호(또는 같은 바닥+오브젝트+region)로 이어진 칸을 채운다
        const sigOf = (cx: number, cy: number) =>
          startTile >= 0
            ? String(
                decodeLoreTileAt(
                  ctx.tileTable,
                  map,
                  cx,
                  cy,
                  ctx.mapName,
                  evGrid.get(cy * map.width + cx) ?? null,
                  ctx.fallback,
                  palette,
                ),
              )
            : `${getTile(map, 0, cx, cy)}:${getTile(map, 2, cx, cy)}:${getTile(map, 3, cx, cy)}:${getTile(map, 5, cx, cy)}`;
        const targetSig = sigOf(x, y);
        if (startTile !== entry.tile) {
          const stack = [[x, y]];
          const seen = new Set<number>([y * map.width + x]);
          while (stack.length > 0) {
            const [cx, cy] = stack.pop()!;
            if (applyLoreTileToMap(map, cx, cy, entry)) changed++;
            for (const [dx, dy] of [
              [1, 0],
              [-1, 0],
              [0, 1],
              [0, -1],
            ]) {
              const nx = cx + dx;
              const ny = cy + dy;
              if (nx < 0 || ny < 0 || nx >= map.width || ny >= map.height) continue;
              const key = ny * map.width + nx;
              if (seen.has(key) || sigOf(nx, ny) !== targetSig) continue;
              seen.add(key);
              stack.push([nx, ny]);
            }
          }
        }
      } else {
        const v = resolveLayerValue(z, op, ctx.a5Count, warnings);
        const target = getTile(map, z, x, y);
        if (target !== v) {
          const stack = [[x, y]];
          const seen = new Set<number>([y * map.width + x]);
          while (stack.length > 0) {
            const [cx, cy] = stack.pop()!;
            setTile(map, z, cx, cy, v);
            changed++;
            for (const [dx, dy] of [
              [1, 0],
              [-1, 0],
              [0, 1],
              [0, -1],
            ]) {
              const nx = cx + dx;
              const ny = cy + dy;
              if (nx < 0 || ny < 0 || nx >= map.width || ny >= map.height) continue;
              const key = ny * map.width + nx;
              if (seen.has(key) || getTile(map, z, nx, ny) !== target) continue;
              seen.add(key);
              stack.push([nx, ny]);
            }
          }
        }
      }
    } else if (kind === 'setCells') {
      const z = opLayer(op);
      const x0 = opInt(op, 'x');
      const y0 = opInt(op, 'y');
      const rows = op.rows;
      if (!Array.isArray(rows) || !rows.every((r) => Array.isArray(r))) {
        throw new StoreError(400, 'setCells 의 rows 는 2차원 배열', '예: "rows":[[44,44],[44,23]]');
      }
      const isA5 = op.as === 'a5';
      if (isA5 && z !== 0) {
        throw new StoreError(
          400,
          `setCells 의 as:"a5" 는 ground(0) 레이어 전용인데 z=${z} 에 사용됨`,
          '원작 타일 배열은 layer:"tile", 다른 레이어는 as 없이 값을 줄 것',
        );
      }
      for (let ry = 0; ry < rows.length; ry++) {
        const row = rows[ry] as unknown[];
        for (let rx = 0; rx < row.length; rx++) {
          const cell = row[rx];
          if (cell === null || cell === undefined) continue;
          const x = x0 + rx;
          const y = y0 + ry;
          if (x < 0 || y < 0 || x >= map.width || y >= map.height) continue;

          if (z === -1) {
            if (typeof cell !== 'number' || !Number.isInteger(cell)) {
              throw new StoreError(400, `setCells(tile) 값이 정수가 아님: ${JSON.stringify(cell)} (${x},${y})`);
            }
            if (cell < 0) continue; // -1 은 건너뛰기 허용 (부분 마스킹 편의)
            const entry = requireLoreTileEntry(ctx.tileTable, ctx.mapName, ctx.fallback, cell);
            if (applyLoreTileToMap(map, x, y, entry)) changed++;
          } else if (z === 5 && typeof cell === 'string') {
            const parsed = parseActionName(cell);
            if (parsed === null) {
              throw new StoreError(400, `setCells(region) 알 수 없는 액션: ${cell} (${x},${y})`);
            }
            const v = parsed === 'AUTO' ? 0 : actionToRegion(parsed);
            if (getTile(map, 5, x, y) !== v) {
              setTile(map, 5, x, y, v);
              changed++;
            }
          } else {
            if (typeof cell !== 'number') continue;
            let v: number;
            if (isA5) {
              if (!Number.isInteger(cell) || cell < 0 || cell >= ctx.a5Count) {
                throw new StoreError(400, `setCells a5 인덱스 범위 밖: ${cell} (${x},${y})`, `0~${ctx.a5Count - 1} 정수`);
              }
              v = A5_BASE + cell;
            } else {
              v = checkRawValue(z, cell, ctx.a5Count, warnings);
            }
            if (getTile(map, z, x, y) !== v) {
              setTile(map, z, x, y, v);
              changed++;
            }
          }
        }
      }
    } else if (kind === 'setAction') {
      if (typeof op.action !== 'string') {
        throw new StoreError(
          400,
          'setAction op 에는 action 문자열이 필요',
          'AUTO | EVENT | TALK | SIGN | ENTER | BLOCK | MOVE | WATER | SWAMP | LAVA',
        );
      }
      const parsed = parseActionName(op.action);
      if (parsed === null) {
        throw new StoreError(
          400,
          `알 수 없는 action 이름: ${op.action}`,
          'AUTO | EVENT | TALK | SIGN | ENTER | BLOCK | MOVE | WATER | SWAMP | LAVA',
        );
      }
      const w = op.w !== undefined ? opInt(op, 'w') : 1;
      const h = op.h !== undefined ? opInt(op, 'h') : 1;
      const r = clampRegion(map, opInt(op, 'x'), opInt(op, 'y'), w, h);
      for (let y = r.y; y < r.y + r.h; y++) {
        for (let x = r.x; x < r.x + r.w; x++) {
          const nextReg =
            parsed === 'AUTO'
              ? 0
              : regionForAction(getTile(map, 0, x, y), getTile(map, 2, x, y), getTile(map, 3, x, y), parsed);
          if (getTile(map, 5, x, y) !== nextReg) {
            setTile(map, 5, x, y, nextReg);
            changed++;
          }
        }
      }
    } else if (kind === 'clearCell') {
      const w = op.w !== undefined ? opInt(op, 'w') : 1;
      const h = op.h !== undefined ? opInt(op, 'h') : 1;
      const r = clampRegion(map, opInt(op, 'x'), opInt(op, 'y'), w, h);
      const defTileNum =
        (ctx.mapName ? ctx.tileTable?.maps[ctx.mapName]?.default : undefined) ??
        ctx.fallback?.defaultTile ??
        0;
      const defEntry =
        defTileNum > 0 ? resolveLoreTile(ctx.tileTable, ctx.mapName, defTileNum, ctx.fallback, true) : null;
      for (let y = r.y; y < r.y + r.h; y++) {
        for (let x = r.x; x < r.x + r.w; x++) {
          if (defEntry) {
            if (applyLoreTileToMap(map, x, y, defEntry)) changed++;
          } else {
            let cellChanged = false;
            if (getTile(map, 0, x, y) !== A5_BASE) {
              setTile(map, 0, x, y, A5_BASE);
              cellChanged = true;
            }
            for (const z of [1, 2, 3, 5]) {
              if (getTile(map, z, x, y) !== 0) {
                setTile(map, z, x, y, 0);
                cellChanged = true;
              }
            }
            if (cellChanged) changed++;
          }
        }
      }
    } else if (kind === 'resize') {
      const w = Math.floor(Number(op.width));
      const h = Math.floor(Number(op.height));
      if (!Number.isInteger(w) || !Number.isInteger(h) || w < 1 || h < 1 || w > 256 || h > 256) {
        throw new StoreError(400, `resize 크기 범위 밖: ${op.width}×${op.height}`, '1~256');
      }
      resizeMap(map, w, h);
      changed = 1;
    } else if (kind === 'setDisplayName') {
      map.displayName = String(op.displayName ?? '');
      changed = 1;
    } else {
      throw new StoreError(
        400,
        `알 수 없는 op: ${kind}`,
        'set | rect | fill | setCells | setAction | clearCell | resize | setDisplayName',
      );
    }
    results.push({ op: kind, changed });
  }
  return results;
}

// ── 검증 ────────────────────────────────────────────────────────────

interface Issue {
  severity: 'error' | 'warning' | 'info';
  message: string;
}

function validateMap(
  store: Store,
  map: MvMap,
  a5Count: number,
  info: LoreMapInfoRecord | null,
): Issue[] {
  const issues: Issue[] = [];
  const size = map.width * map.height;
  if (map.data.length !== size * NUM_LAYERS) {
    issues.push({
      severity: map.data.length < size * NUM_LAYERS ? 'error' : 'warning',
      message: `data 길이 ${map.data.length} ≠ width*height*6 (${size * NUM_LAYERS})`,
    });
  }
  const badCells: Record<string, number> = {};
  for (let y = 0; y < map.height; y++) {
    for (let x = 0; x < map.width; x++) {
      const g = getTile(map, 0, x, y);
      if (g !== 0 && (g < A5_BASE || g >= A5_BASE + a5Count)) badCells.ground = (badCells.ground ?? 0) + 1;
      for (const z of [1, 2, 3]) {
        const v = getTile(map, z, x, y);
        if (v < 0 || v > 255) badCells[`obj${z}`] = (badCells[`obj${z}`] ?? 0) + 1;
        else if (v >= 240) badCells[`obj${z}_shadowSprite`] = (badCells[`obj${z}_shadowSprite`] ?? 0) + 1;
      }
      const s = getTile(map, 4, x, y);
      if (s < 0 || s > 15) badCells.shadow = (badCells.shadow ?? 0) + 1;
      const r = getTile(map, 5, x, y);
      if (r < 0 || r > 255) badCells.region = (badCells.region ?? 0) + 1;
      else if (r > 10) badCells.regionUnused = (badCells.regionUnused ?? 0) + 1;
    }
  }
  if (badCells.ground) {
    issues.push({
      severity: 'warning',
      message: `ground 에 Lore_A5 범위(0, ${A5_BASE}~${A5_BASE + a5Count - 1}) 밖 값 ${badCells.ground}개`,
    });
  }
  if (badCells.obj1) issues.push({ severity: 'error', message: `decor(L1) 에 0~255 밖 값 ${badCells.obj1}개` });
  if (badCells.obj2) issues.push({ severity: 'error', message: `objLower(L2) 에 0~255 밖 값 ${badCells.obj2}개` });
  if (badCells.obj3) issues.push({ severity: 'error', message: `objUpper(L3) 에 0~255 밖 값 ${badCells.obj3}개` });
  const shadowSprites =
    (badCells.obj1_shadowSprite ?? 0) + (badCells.obj2_shadowSprite ?? 0) + (badCells.obj3_shadowSprite ?? 0);
  if (shadowSprites > 0) {
    issues.push({
      severity: 'warning',
      message: `B 레이어(L1~L3)에 야간 그림자 예약 스프라이트(240~255)가 ${shadowSprites}개 배치됨`,
    });
  }
  if (badCells.shadow) issues.push({ severity: 'error', message: `shadow 에 0~15 밖 값 ${badCells.shadow}개` });
  if (badCells.region) issues.push({ severity: 'error', message: `region 에 0~255 밖 값 ${badCells.region}개` });
  if (badCells.regionUnused) {
    issues.push({
      severity: 'warning',
      message: `region 에 Lore2026 미사용 코드(10~255)가 ${badCells.regionUnused}개 있음 (유효 행동 코드: 1~9, 0=자동)`,
    });
  }

  if (info && typeof info.cm2 === 'string') {
    const cm2Full = path.join(store.assetsDir, info.cm2);
    if (!fs.existsSync(cm2Full)) {
      issues.push({
        severity: 'warning',
        message: `MapInfos.json 의 cm2 대본 파일이 아직 없음: assets/${info.cm2}`,
      });
    }
  }

  const posSeen = new Map<number, string>();
  for (let i = 0; i < map.events.length; i++) {
    const ev = map.events[i];
    if (!ev) continue;
    if (
      typeof ev !== 'object' ||
      Array.isArray(ev) ||
      typeof ev.name !== 'string' ||
      typeof ev.x !== 'number' ||
      typeof ev.y !== 'number'
    ) {
      issues.push({
        severity: 'error',
        message: `events[${i}] 가 MV 이벤트 형태가 아님 (name/x/y 필요): ${JSON.stringify(ev).slice(0, 80)}`,
      });
      continue;
    }
    if (ev.id !== i) {
      issues.push({
        severity: 'error',
        message: `이벤트 "${ev.name}" 의 id(${ev.id})가 배열 인덱스(${i})와 다름 — MV 규약 위반`,
      });
    }
    if (ev.x < 0 || ev.y < 0 || ev.x >= map.width || ev.y >= map.height) {
      issues.push({ severity: 'error', message: `이벤트 "${ev.name}" (${ev.x},${ev.y}) 가 맵 밖` });
    }
    if (eventTypeOf(ev.name) === 'UNKNOWN') {
      issues.push({
        severity: 'info',
        message: `이벤트 "${ev.name}" 의 이름 접두사가 TALK/SIGN/EVENT/ENTER/NPC 가 아님 — 게임이 타입을 인식 못함`,
      });
    }
    const key = ev.y * map.width + ev.x;
    if (posSeen.has(key)) {
      issues.push({
        severity: 'warning',
        message: `이벤트 "${ev.name}" 가 "${posSeen.get(key)}" 와 같은 타일 (${ev.x},${ev.y}) 에 있음`,
      });
    } else {
      posSeen.set(key, ev.name);
    }
  }
  return issues;
}

// ── 새 맵 생성 ──────────────────────────────────────────────────────

function newMvMap(
  width: number,
  height: number,
  displayName: string,
  groundA5: number,
  shadow: number,
  fillEntry?: ResolvedLoreTile | null,
): MvMap {
  const map: MvMap = {
    autoplayBgm: false,
    autoplayBgs: false,
    battleback1Name: '',
    battleback2Name: '',
    bgm: { name: '', pan: 0, pitch: 100, volume: 90 },
    bgs: { name: '', pan: 0, pitch: 100, volume: 90 },
    disableDashing: false,
    displayName,
    encounterList: [],
    encounterStep: 30,
    height,
    note: '',
    parallaxLoopX: false,
    parallaxLoopY: false,
    parallaxName: '',
    parallaxShow: true,
    parallaxSx: 0,
    parallaxSy: 0,
    scrollType: 0,
    specifyBattleback: false,
    tilesetId: 7,
    width,
    data: new Array(width * height * NUM_LAYERS).fill(0),
    events: [null],
  } as unknown as MvMap;
  const size = width * height;
  if (fillEntry) {
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        applyLoreTileToMap(map, x, y, fillEntry);
      }
    }
  } else {
    for (let i = 0; i < size; i++) map.data[i] = A5_BASE + groundA5;
  }
  if (shadow > 0) {
    for (let i = 0; i < size; i++) map.data[4 * size + i] = shadow;
  }
  return map;
}

// ── 팔레트 카탈로그 ─────────────────────────────────────────────────

function paletteCatalog(store: Store, fileParam: string | null): unknown {
  const a5Count = getA5Count(store);
  const a5Pages = Math.ceil(a5Count / A5_PAGE);
  let mapTiles: unknown = undefined;

  if (fileParam) {
    const { file, info, map } = readMapFile(store, fileParam);
    const table = readTileTable(store);
    const fb = fallbackMetaFromInfo(info);
    const palette = listMapLoreTiles(table, info?.name ?? null, fb);
    const evGrid = eventActionGrid(map);
    const counts = new Map<number, number>();
    for (let y = 0; y < map.height; y++) {
      for (let x = 0; x < map.width; x++) {
        const t = decodeLoreTileAt(
          table,
          map,
          x,
          y,
          info?.name ?? null,
          evGrid.get(y * map.width + x) ?? null,
          fb,
          palette,
        );
        if (t >= 0) counts.set(t, (counts.get(t) ?? 0) + 1);
      }
    }
    mapTiles = {
      file,
      mapName: info?.name ?? null,
      lore: toLoreSummaryMeta(info),
      tiles: palette.map((e) => ({
        tile: e.tile,
        action: e.actionName,
        labelKo: e.labelKo,
        isDefault: e.isDefault,
        usedCount: counts.get(e.tile) ?? 0,
        layers: { a5: e.a5, decor: e.decor, objLower: e.obj0, objUpper: e.obj1, region: e.region },
      })),
    };
  }

  const a5 = [];
  for (let i = 0; i < a5Count; i++) {
    a5.push({ a5: i, page: Math.floor(i / A5_PAGE), rawValue: A5_BASE + i, action: ACTION_NAMES[tileAction(i)] });
  }
  const b = [];
  for (let i = 1; i < 256; i++) {
    b.push({
      b: i,
      action: ACTION_NAMES[objectAction(i)],
      reserved: i >= 240 ? 'night-shadow-overlay' : undefined,
    });
  }
  return {
    note:
      '맵별 원작 타일(0~55) 번호표 이미지는 GET /api/ai/palette.png?kind=tile&file=Map006.json, ' +
      'A5 시트는 /api/ai/palette.png?kind=a5&page=0, B 시트는 /api/ai/palette.png?kind=b 로 한 장에 확인 가능.',
    a5Count,
    a5Pages,
    regions: REGION_PRESETS,
    ...(mapTiles ? { mapTiles } : {}),
    a5,
    b,
  };
}

// ── 라우터 ──────────────────────────────────────────────────────────

export async function handleAiApi(
  store: Store,
  req: IncomingMessage,
  res: ServerResponse,
  url: URL,
  guidePath: string,
): Promise<boolean> {
  if (!url.pathname.startsWith('/api/ai/') && url.pathname !== '/api/ai') return false;
  const method = req.method ?? 'GET';

  let rest: string[];
  try {
    rest = url.pathname.split('/').filter(Boolean).map(decodeURIComponent).slice(2);
  } catch {
    sendError(res, 400, `URL 인코딩이 잘못됨: ${url.pathname}`, '경로의 % 시퀀스를 확인할 것');
    return true;
  }

  try {
    // GET /api/ai — 사용 가이드 (markdown)
    if (rest.length === 0 || (rest.length === 1 && rest[0] === 'guide')) {
      res.statusCode = 200;
      res.setHeader('Content-Type', 'text/markdown; charset=utf-8');
      res.end(fs.readFileSync(guidePath, 'utf-8'));
      return true;
    }

    // GET /api/ai/current — 브라우저 에디터가 지금 열고 있는 맵
    if (rest[0] === 'current' && method === 'GET') {
      const ageMs = uiCurrent.file ? Date.now() - uiCurrent.at : null;
      const active = ageMs !== null && ageMs < 10_000;
      sendJson(res, 200, {
        file: active ? uiCurrent.file : null,
        lastSeenFile: uiCurrent.file,
        ageSeconds: ageMs !== null ? Math.round(ageMs / 1000) : null,
        hint: active
          ? '브라우저 에디터가 이 맵을 열어 두고 있음 — "지금 맵" 요청은 이 파일을 대상으로 할 것'
          : '최근 10초 내 브라우저 에디터 활동 없음 — 대상 맵을 사용자에게 확인할 것',
      });
      return true;
    }

    if (rest[0] === 'palette' && method === 'GET') {
      sendJson(res, 200, paletteCatalog(store, url.searchParams.get('file')));
      return true;
    }

    if (rest[0] === 'palette.png' && method === 'GET') {
      const fileParam = url.searchParams.get('file');
      const kindParam = url.searchParams.get('kind') ?? (fileParam ? 'tile' : 'a5');
      let buf: Buffer;
      if (kindParam === 'tile') {
        if (!fileParam) {
          throw new StoreError(400, 'kind=tile 에는 file 파라미터 필요', '예: ?kind=tile&file=E1_CastleLore');
        }
        const { info } = readMapFile(store, fileParam);
        const table = readTileTable(store);
        const tiles = listMapLoreTiles(table, info?.name ?? null, fallbackMetaFromInfo(info));
        buf = renderPaletteSheet(store, { kind: 'tile', tiles });
      } else if (kindParam === 'a5') {
        const pageRaw = url.searchParams.get('page');
        const page = pageRaw !== null && pageRaw !== '' ? intParam(url, 'page', 0) : null;
        buf = renderPaletteSheet(store, { kind: 'a5', page });
      } else if (kindParam === 'b') {
        buf = renderPaletteSheet(store, { kind: 'b' });
      } else {
        throw new StoreError(400, `알 수 없는 palette.png kind: ${kindParam}`, '사용 가능: tile | a5 | b');
      }
      res.statusCode = 200;
      res.setHeader('Content-Type', 'image/png');
      res.end(buf);
      return true;
    }

    if (rest[0] === 'tile.png' && method === 'GET') {
      const a5 = url.searchParams.get('a5');
      const b = url.searchParams.get('b');
      const a5Count = getA5Count(store);
      if (a5 !== null && b !== null) {
        throw new StoreError(400, 'a5 와 b 를 동시에 지정할 수 없음', '한 번에 하나만 — a5= 또는 b=');
      }
      const raw = a5 ?? b;
      if (raw === null) throw new StoreError(400, 'a5= 또는 b= 파라미터 필요');
      const id = Number(raw);
      if (!Number.isInteger(id)) {
        throw new StoreError(
          400,
          `타일 id 가 정수가 아님: ${raw}`,
          a5 !== null ? `a5 는 0~${a5Count - 1}` : 'b 는 1~255',
        );
      }
      const buf = a5 !== null ? renderTile(store, 'a5', id) : renderTile(store, 'b', id);
      res.statusCode = 200;
      res.setHeader('Content-Type', 'image/png');
      res.end(buf);
      return true;
    }

    if (rest[0] !== 'maps') {
      throw new StoreError(404, `알 수 없는 경로: /api/ai/${rest.join('/')}`, 'GET /api/ai 에서 전체 API 목록 확인');
    }

    // /api/ai/maps
    if (rest.length === 1) {
      if (method === 'GET') {
        let { maps } = listMapFiles(store);
        const epFilter = url.searchParams.get('episode');
        if (epFilter !== null && epFilter !== '') {
          const ep = Number(epFilter);
          maps = maps.filter((m) => m.lore?.episode === ep);
        }
        const q = url.searchParams.get('q')?.trim().toLowerCase();
        if (q) {
          maps = maps.filter(
            (m) =>
              m.file.toLowerCase().includes(q) ||
              m.displayName.toLowerCase().includes(q) ||
              (m.lore?.name.toLowerCase().includes(q) ?? false) ||
              (m.lore?.title?.toLowerCase().includes(q) ?? false),
          );
        }
        sendJson(res, 200, { maps });
        return true;
      }

      if (method === 'POST') {
        const body = (await readJsonBody(req)) as Record<string, unknown>;
        const a5Count = getA5Count(store);
        const width = Math.floor(Number(body.width));
        const height = Math.floor(Number(body.height));
        if (!Number.isInteger(width) || !Number.isInteger(height) || width < 1 || height < 1 || width > 256 || height > 256) {
          throw new StoreError(400, `width/height 범위 밖: ${body.width}×${body.height}`, '1~256');
        }

        const infos = readMapInfos(store);
        let maxId = 0;
        let maxOrder = 0;
        for (const e of infos) {
          if (!e) continue;
          maxId = Math.max(maxId, Number(e.id) || 0);
          maxOrder = Math.max(maxOrder, Number(e.order) || 0);
        }
        const nextId = maxId + 1;

        // 등록 정보 해석 (registerAs 또는 key 지정 시 MapInfos.json + tiletable.json 등록)
        const rawKey = typeof body.key === 'string' ? body.key.trim() : '';
        const rawReg = typeof body.registerAs === 'string' ? body.registerAs.trim() : '';
        const wantsRegister = rawReg.length > 0 || rawKey.length > 0;

        let episode = typeof body.episode === 'number' ? Math.floor(body.episode) : 1;
        let mapKey = rawKey;
        let logicalName = rawReg;

        if (wantsRegister) {
          const m = /^E([123])_([A-Za-z0-9_]+)$/.exec(rawReg);
          if (m) {
            if (body.episode === undefined) episode = Number(m[1]);
            if (!mapKey) mapKey = m[2];
          }
          if (episode < 1 || episode > 3) {
            throw new StoreError(400, `episode 는 1, 2, 3 중 하나여야 함: ${episode}`);
          }
          if (!mapKey) mapKey = rawReg.replace(/^E[123]_/, '');
          if (!/^[A-Za-z0-9_]+$/.test(mapKey)) {
            throw new StoreError(400, `잘못된 맵 key: ${mapKey}`, '영문/숫자/밑줄만 허용, 예: "SecretCave"');
          }
          if (!logicalName) logicalName = `E${episode}_${mapKey}`;
          if (infos.some((e) => e && e.name === logicalName)) {
            throw new StoreError(409, `MapInfos.json 에 이미 존재하는 맵 이름: ${logicalName}`);
          }
        }

        const mapTypeRaw = typeof body.type === 'string' ? body.type : 'den';
        if (!['town', 'keep', 'ground', 'den'].includes(mapTypeRaw)) {
          throw new StoreError(400, `잘못된 맵 type: ${mapTypeRaw}`, 'town | keep | ground | den');
        }
        const mapType = mapTypeRaw as LoreMapType;
        const defaultTile =
          typeof body.defaultTile === 'number' ? Math.floor(body.defaultTile) : defaultTileForType(mapType);
        if (defaultTile < 0 || defaultTile >= LORE_TILE_COUNT) {
          throw new StoreError(400, `defaultTile 범위 밖: ${defaultTile}`, '0~55');
        }

        // 파일명 결정: 생략 시 Map{nextId:03d}.json 자동 배정 (lore_cm2_check 호환 보장)
        const autoFile = `Map${String(nextId).padStart(3, '0')}.json`;
        const file = typeof body.file === 'string' && body.file.trim().length > 0 ? body.file.trim() : autoFile;
        if (!/^[A-Za-z0-9_.\-가-힣]+\.json$/.test(file) || file.includes('..') || !mapPath(store, file)) {
          throw new StoreError(400, `잘못된 파일 이름: ${file}`, `예: "${autoFile}" (경로 없이, .json 필수)`);
        }
        const targetPath = path.join(store.mapsDir, file);
        if (fs.existsSync(targetPath)) {
          throw new StoreError(409, `이미 존재하는 파일: ${file}`, '기존 맵 수정은 POST /api/ai/maps/{file}/edit');
        }

        const groundA5 = typeof body.groundA5 === 'number' ? body.groundA5 : 0;
        if (!Number.isInteger(groundA5) || groundA5 < 0 || groundA5 >= a5Count) {
          throw new StoreError(400, `groundA5 범위 밖: ${groundA5}`, `0~${a5Count - 1}`);
        }
        const shadow =
          typeof body.shadow === 'number'
            ? Math.floor(body.shadow)
            : mapType === 'den'
              ? 15
              : 0;
        if (!Number.isInteger(shadow) || shadow < 0 || shadow > 15) {
          throw new StoreError(400, `shadow 범위 밖: ${shadow}`, '0~15');
        }

        const title =
          typeof body.title === 'string' && body.title.trim().length > 0
            ? body.title.trim()
            : typeof body.displayName === 'string' && body.displayName.trim().length > 0
              ? body.displayName.trim()
              : logicalName || file.replace(/\.json$/, '');
        const displayName = typeof body.displayName === 'string' ? body.displayName : title;

        const table = readTileTable(store);
        const fillEntry =
          body.groundA5 === undefined && table && defaultTile > 0
            ? resolveLoreTile(table, null, defaultTile, { episode, type: mapType, defaultTile }, true)
            : null;

        const map = newMvMap(width, height, displayName, groundA5, shadow, fillEntry);
        const rev = writeMapFile(store, file, map);

        let registered: LoreMapInfoRecord | null = null;
        let cm2Created: string | null = null;
        if (wantsRegister) {
          const cm2Rel = `ep${episode}/${mapKey}.cm2`;
          const entry: LoreMapInfoRecord = {
            id: nextId,
            expanded: false,
            name: logicalName,
            order: maxOrder + 1,
            parentId: 0,
            scrollX: 0,
            scrollY: 0,
            ...(file !== autoFile ? { json: file } : {}),
            cm2: cm2Rel,
            episode,
            key: mapKey,
            title,
            type: mapType,
            default: defaultTile,
          };
          infos.push(entry);
          writeMapInfos(store, infos);
          registered = entry;

          if (table) {
            table.maps[logicalName] = {
              episode,
              key: mapKey,
              type: mapType,
              default: defaultTile,
              tiles: {},
            };
            writeTileTable(store, table);
          }

          if (body.createCm2 !== false) {
            const cm2Full = path.join(store.assetsDir, cm2Rel);
            if (!fs.existsSync(cm2Full)) {
              fs.mkdirSync(path.dirname(cm2Full), { recursive: true });
              fs.writeFileSync(cm2Full, 'include("common/const.cm2")\n', 'utf-8');
              cm2Created = cm2Rel;
            }
          }
        }

        sendJson(res, 201, { ok: true, file, rev, registered, cm2Created });
        return true;
      }
    }

    const fileParam = rest[1];
    const sub = rest[2];

    // GET /api/ai/maps/{file} — 요약 (원작 타일 팔레트 + 사용 빈도 포함!)
    if (rest.length === 2 && method === 'GET') {
      const { file, info, map, rev } = readMapFile(store, fileParam);
      const table = readTileTable(store);
      const fb = fallbackMetaFromInfo(info);
      const palette = listMapLoreTiles(table, info?.name ?? null, fb);
      const evGrid = eventActionGrid(map);

      const tileCounts = new Map<number, number>();
      let customCells = 0;
      if (palette.length > 0) {
        for (let y = 0; y < map.height; y++) {
          for (let x = 0; x < map.width; x++) {
            const t = decodeLoreTileAt(
              table,
              map,
              x,
              y,
              info?.name ?? null,
              evGrid.get(y * map.width + x) ?? null,
              fb,
              palette,
            );
            if (t >= 0) tileCounts.set(t, (tileCounts.get(t) ?? 0) + 1);
            else customCells++;
          }
        }
      }

      const layers: Record<string, unknown> = {};
      for (const [name, z] of [
        ['ground', 0],
        ['decor', 1],
        ['objLower', 2],
        ['objUpper', 3],
        ['shadow', 4],
        ['region', 5],
      ] as const) {
        const counts = new Map<number, number>();
        const size = map.width * map.height;
        for (let i = 0; i < size; i++) {
          const v = map.data[z * size + i] ?? 0;
          counts.set(v, (counts.get(v) ?? 0) + 1);
        }
        const top = [...counts.entries()]
          .sort((a, b) => b[1] - a[1])
          .slice(0, 10)
          .map(([value, count]) => {
            if (z === 0 && value >= A5_BASE) return { value, a5: a5Index(value), count };
            if (z === 5 && value >= 1 && value <= 9) {
              const act = regionToAction(value);
              return { value, action: act !== null ? ACTION_NAMES[act] : 'AUTO', count };
            }
            return { value, count };
          });
        layers[name] = { distinctValues: counts.size, nonZero: size - (counts.get(0) ?? 0), top };
      }

      sendJson(res, 200, {
        file,
        rev,
        width: map.width,
        height: map.height,
        displayName: map.displayName ?? '',
        tilesetId: map.tilesetId ?? null,
        coordNote: 'API 좌표는 0-based (0..width-1, 0..height-1). CM2 대본(.cm2) 좌표는 1-based (x+1, y+1).',
        lore: toLoreSummaryMeta(info),
        tilePalette: palette.map((e) => ({
          tile: e.tile,
          action: e.actionName,
          labelKo: e.labelKo,
          isDefault: e.isDefault,
          usedCount: tileCounts.get(e.tile) ?? 0,
          layers: { a5: e.a5, decor: e.decor, objLower: e.obj0, objUpper: e.obj1, region: e.region },
        })),
        customCells,
        layers,
        events: map.events.filter(Boolean).map((ev) => eventView(ev!)),
      });
      return true;
    }

    // GET /api/ai/maps/{file}/region
    if (sub === 'region' && method === 'GET') {
      const { file, info, map, rev } = readMapFile(store, fileParam);
      const z = parseLayer(url.searchParams.get('layer'));
      const r = clampRegion(
        map,
        intParam(url, 'x', 0),
        intParam(url, 'y', 0),
        intParam(url, 'w', map.width),
        intParam(url, 'h', map.height),
      );
      if (r.w * r.h > 20000) {
        throw new StoreError(400, `영역이 너무 큼 (${r.w}×${r.h}=${r.w * r.h}칸)`, '한 번에 20000칸 이하로 나눠 조회');
      }

      if (z === -1) {
        const table = readTileTable(store);
        const fb = fallbackMetaFromInfo(info);
        const palette = listMapLoreTiles(table, info?.name ?? null, fb);
        const byTile = new Map(palette.map((e) => [e.tile, e]));
        const evGrid = eventActionGrid(map);
        const seen = new Set<number>();
        const rows: number[][] = [];
        for (let y = r.y; y < r.y + r.h; y++) {
          const row: number[] = [];
          for (let x = r.x; x < r.x + r.w; x++) {
            const t = decodeLoreTileAt(
              table,
              map,
              x,
              y,
              info?.name ?? null,
              evGrid.get(y * map.width + x) ?? null,
              fb,
              palette,
            );
            row.push(t);
            seen.add(t);
          }
          rows.push(row);
        }
        const legend: Record<string, string> = {};
        for (const t of [...seen].sort((a, b) => a - b)) {
          if (t < 0) legend['-1'] = 'CUSTOM (원작 0~55 표 밖의 개별 레이어 조합)';
          else {
            const e = byTile.get(t);
            if (e) legend[String(t)] = `${e.actionName} (${e.labelKo})`;
          }
        }
        sendJson(res, 200, { file, rev, layer: 'tile', encoding: 'tile', ...r, legend, rows });
        return true;
      }

      const asMode = url.searchParams.get('as');
      const asA5 = asMode === 'a5' && z === 0;
      const asAction = asMode === 'action' && z === 5;
      const rows: (number | string)[][] = [];
      for (let y = r.y; y < r.y + r.h; y++) {
        const row: (number | string)[] = [];
        for (let x = r.x; x < r.x + r.w; x++) {
          const v = getTile(map, z, x, y);
          if (asA5) row.push(a5Index(v));
          else if (asAction) {
            const act = regionToAction(v);
            row.push(act !== null ? ACTION_NAMES[act] : 'AUTO');
          } else row.push(v);
        }
        rows.push(row);
      }
      const encoding = asA5 ? 'a5' : asAction ? 'action' : 'raw';
      sendJson(res, 200, { file, rev, layer: z, encoding, ...r, rows });
      return true;
    }

    // POST /api/ai/maps/{file}/edit — 배치 편집
    if (sub === 'edit' && method === 'POST') {
      const { file, info, map } = readMapFile(store, fileParam);
      const body = (await readJsonBody(req)) as Record<string, unknown>;
      if (!Array.isArray(body.ops) || body.ops.length === 0) {
        throw new StoreError(
          400,
          'ops 배열 필요',
          '예: {"ops":[{"op":"set","layer":"tile","x":10,"y":12,"tile":44}]}',
        );
      }
      const warnings: string[] = [];
      const ctx: EditContext = {
        a5Count: getA5Count(store),
        tileTable: readTileTable(store),
        mapName: info?.name ?? null,
        fallback: fallbackMetaFromInfo(info),
      };
      const results = applyOps(map, body.ops, ctx, warnings);
      const rev = writeMapFile(store, file, map);
      sendJson(res, 200, {
        ok: true,
        file,
        rev,
        results,
        totalChanged: results.reduce((s, r) => s + r.changed, 0),
        warnings,
      });
      return true;
    }

    // /api/ai/maps/{file}/events[...]
    if (sub === 'events') {
      const { file, map } = readMapFile(store, fileParam);
      if (rest.length === 3 && method === 'GET') {
        sendJson(res, 200, { file, events: map.events.filter(Boolean).map((ev) => eventView(ev!)) });
        return true;
      }
      if (rest.length === 3 && method === 'POST') {
        const body = (await readJsonBody(req)) as Record<string, unknown>;
        const typePrefix = typeof body.type === 'string' ? body.type : null;
        let name = typeof body.name === 'string' ? body.name : null;
        if (!name) {
          if (!typePrefix || !['TALK', 'SIGN', 'EVENT', 'ENTER', 'NPC'].includes(typePrefix)) {
            throw new StoreError(400, 'name 또는 type(TALK|SIGN|EVENT|ENTER|NPC) 필요', 'type 만 주면 TALK001 식으로 자동 명명');
          }
          let maxNum = 0;
          for (const e of map.events) {
            if (!e || !e.name.startsWith(typePrefix)) continue;
            const n = parseInt(e.name.slice(typePrefix.length), 10);
            if (!Number.isNaN(n)) maxNum = Math.max(maxNum, n);
          }
          name = `${typePrefix}${String(maxNum + 1).padStart(3, '0')}`;
        }
        const id = nextEventId(map);
        const ev = newEvent(id, name, 0, 0);
        placeEvent(map, ev);
        applyEventFields(map, ev, body);
        const rev = writeMapFile(store, file, map);
        sendJson(res, 201, { ok: true, file, rev, event: eventView(ev) });
        return true;
      }
      if (rest.length === 4) {
        const id = Number(rest[3]);
        const ev = map.events[id];
        if (!ev) {
          throw new StoreError(
            404,
            `이벤트 id ${id} 없음`,
            `존재하는 id: ${map.events.filter(Boolean).map((e) => e!.id).join(', ') || '(없음)'}`,
          );
        }
        if (method === 'GET') {
          sendJson(res, 200, eventView(ev));
          return true;
        }
        if (method === 'PATCH') {
          const body = (await readJsonBody(req)) as Record<string, unknown>;
          applyEventFields(map, ev, body);
          const rev = writeMapFile(store, file, map);
          sendJson(res, 200, { ok: true, file, rev, event: eventView(ev) });
          return true;
        }
        if (method === 'DELETE') {
          map.events[id] = null;
          const rev = writeMapFile(store, file, map);
          sendJson(res, 200, { ok: true, file, rev, deleted: id });
          return true;
        }
      }
    }

    // GET /api/ai/maps/{file}/passability
    if (sub === 'passability' && method === 'GET') {
      const { file, map, rev } = readMapFile(store, fileParam);
      const r = clampRegion(
        map,
        intParam(url, 'x', 0),
        intParam(url, 'y', 0),
        intParam(url, 'w', map.width),
        intParam(url, 'h', map.height),
      );
      if (r.w * r.h > 20000) throw new StoreError(400, `영역이 너무 큼 (${r.w}×${r.h}칸)`, '20000칸 이하로 나눠 조회');
      const evType = eventActionGrid(map);
      const rows: string[][] = [];
      for (let y = r.y; y < r.y + r.h; y++) {
        const row: string[] = [];
        for (let x = r.x; x < r.x + r.w; x++) {
          row.push(
            ACTION_NAMES[
              unitAction(
                getTile(map, 0, x, y),
                getTile(map, 2, x, y),
                getTile(map, 3, x, y),
                getTile(map, 5, x, y),
                evType.get(y * map.width + x) ?? null,
              )
            ],
          );
        }
        rows.push(row);
      }
      sendJson(res, 200, {
        file,
        rev,
        ...r,
        rows,
        legend:
          'MOVE=통행 가능, BLOCK=벽, WATER/SWAMP/LAVA/CLIFF=지형 효과, ENTER/SIGN/TALK=부딪혀 상호작용(통행 불가), EVENT=밟으면 발동(통행 가능)',
      });
      return true;
    }

    // GET /api/ai/maps/{file}/validate
    if (sub === 'validate' && method === 'GET') {
      const { file, info, map, rev } = readMapFile(store, fileParam);
      const issues = validateMap(store, map, getA5Count(store), info);
      sendJson(res, 200, { file, rev, ok: !issues.some((i) => i.severity === 'error'), issues });
      return true;
    }

    // GET /api/ai/maps/{file}/preview.png
    if (sub === 'preview.png' && method === 'GET') {
      const { info, map } = readMapFile(store, fileParam);
      const r = clampRegion(
        map,
        intParam(url, 'x', 0),
        intParam(url, 'y', 0),
        intParam(url, 'w', map.width),
        intParam(url, 'h', map.height),
      );
      if (r.w === 0 || r.h === 0) {
        throw new StoreError(
          400,
          `요청 영역이 맵과 겹치지 않음 (맵 ${map.width}×${map.height})`,
          'x/y/w/h 가 맵 범위 안에 오도록 조정할 것',
        );
      }
      const tilePx = Math.max(2, Math.min(48, intParam(url, 'tile', 16)));
      const px = url.searchParams.get('playerX');
      const py = url.searchParams.get('playerY');
      const defaultMoonlight = info?.type === 'den' || info?.type === 'keep' ? '0' : '1';
      const moonParam = url.searchParams.get('moonlight') ?? defaultMoonlight;
      const buf = renderPreview(store, map, {
        ...r,
        tilePx,
        night: url.searchParams.get('night') === '1',
        moonlight: moonParam !== '0',
        playerX: px !== null ? Number(px) : null,
        playerY: py !== null ? Number(py) : null,
        sight: Math.max(1, Math.min(5, intParam(url, 'sight', 2))),
        events: url.searchParams.get('events') !== '0',
        grid: url.searchParams.get('grid') === '1',
        coords: url.searchParams.get('coords') === '1',
      });
      res.statusCode = 200;
      res.setHeader('Content-Type', 'image/png');
      res.end(buf);
      return true;
    }

    // 혼동 방지: /api/ai/maps/{file}/info 도 요약과 동일하게 안내하거나 MapInfos 항목 반환
    if (sub === 'info' && method === 'GET') {
      const { file, info } = readMapFile(store, fileParam);
      sendJson(res, 200, { file, mapName: info?.name ?? null, infoFile: info ? infoFileName(info) : file, lore: info });
      return true;
    }

    throw new StoreError(
      404,
      `알 수 없는 경로 또는 메서드: ${method} /api/ai/${rest.join('/')}`,
      'GET /api/ai 에서 전체 API 목록 확인',
    );
  } catch (e) {
    if (e instanceof StoreError) {
      sendError(res, e.status, e.message, e.hint);
    } else if (e instanceof SyntaxError) {
      sendError(res, 400, `요청 본문 JSON 파싱 실패: ${e.message}`);
    } else {
      sendError(res, 500, String(e));
    }
    return true;
  }
}
