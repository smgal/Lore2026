// 맵 & 팔레트 → PNG 렌더링 (node 측, pngjs). AI 가 편집 결과와 타일 번호표를 눈으로 확인하는 용도.
// 합성 순서는 lore2026_app(MapTileSprites)과 동일: L0 지면(A5) → L1 바닥 장식(B) → L2 obj0(B) → L3 obj1(B) → 야간 그림자.
import fs from 'node:fs';
import path from 'node:path';
import { PNG } from 'pngjs';
import { lightBitFor, shadowIx } from '../src/lighting.ts';
import { eventActionGrid, getTile, type MvMap } from '../src/mvmap.ts';
import {
  ACTION_ENTER,
  ACTION_EVENT,
  ACTION_LAVA,
  ACTION_MOVE,
  ACTION_NONE,
  ACTION_SIGN,
  ACTION_SWAMP,
  ACTION_TALK,
  ACTION_WATER,
  A5_COLS,
  A5_PAGE,
  B_COUNT,
  B_SHADOW_BASE,
  SRC_TILE,
  a5CountFromSize,
  a5Rect,
  bRect,
  unitAction,
  type SheetRect,
} from '../src/rules.ts';
import type { ResolvedLoreTile } from '../src/tiletable.ts';
import { StoreError, type Store } from './store.ts';

export interface PreviewOpts {
  x: number;
  y: number;
  w: number;
  h: number;
  tilePx: number; // 출력 타일 한 변 px
  night: boolean;
  moonlight: boolean;
  playerX: number | null; // null = 광원 미리보기 없음
  playerY: number | null;
  sight: number;
  events: boolean; // 상호작용·이벤트 타일 색 테두리 표시 (events[] + L5 region + B NPC/표지판/문)
  grid: boolean; // 격자선 표시 (5칸마다 강조)
  coords: boolean; // 상단·좌측에 좌표 눈금자 여백 표시 (저비용 비전 AI 좌표 오독 방지)
}

const ACTION_BORDER_RGB: Record<number, [number, number, number]> = {
  [ACTION_TALK]: [240, 80, 220], // 마젠타
  [ACTION_SIGN]: [60, 220, 230], // 시안
  [ACTION_EVENT]: [90, 230, 90], // 초록
  [ACTION_ENTER]: [240, 220, 60], // 노랑
  [ACTION_NONE]: [230, 60, 60], // 빨강
  [ACTION_MOVE]: [120, 200, 120], // 연초록
  [ACTION_WATER]: [70, 110, 240], // 파랑
  [ACTION_SWAMP]: [160, 90, 230], // 보라
  [ACTION_LAVA]: [240, 140, 40], // 주황
};

const sheetCache = new Map<string, { mtimeMs: number; png: PNG }>();

function loadSheet(store: Store, name: string): PNG {
  const p = path.join(store.imagesDir, name);
  if (!fs.existsSync(p)) throw new StoreError(500, `타일 시트 없음: ${p}`);
  const st = fs.statSync(p);
  const cached = sheetCache.get(p);
  if (cached && cached.mtimeMs === st.mtimeMs) return cached.png;
  const png = PNG.sync.read(fs.readFileSync(p));
  sheetCache.set(p, { mtimeMs: st.mtimeMs, png });
  return png;
}

// ── 3×5 비트맵 글리프 (숫자·기호 — 외부 폰트 의존 없이 PNG 에 선명한 번호 출력) ──

const GLYPHS_3X5: Record<string, number> = {
  '0': 0b111_101_101_101_111,
  '1': 0b010_110_010_010_111,
  '2': 0b111_001_111_100_111,
  '3': 0b111_001_111_001_111,
  '4': 0b101_101_111_001_001,
  '5': 0b111_100_111_001_111,
  '6': 0b111_100_111_101_111,
  '7': 0b111_001_001_010_010,
  '8': 0b111_101_111_101_111,
  '9': 0b111_101_111_001_111,
  '-': 0b000_000_111_000_000,
  '#': 0b101_111_101_111_101,
  '*': 0b101_010_111_010_101,
};

function setPx(dst: PNG, x: number, y: number, r: number, g: number, b: number, alpha = 255): void {
  if (x < 0 || y < 0 || x >= dst.width || y >= dst.height) return;
  const di = (y * dst.width + x) * 4;
  if (alpha >= 255) {
    dst.data[di] = r;
    dst.data[di + 1] = g;
    dst.data[di + 2] = b;
    dst.data[di + 3] = 255;
  } else {
    const a = alpha / 255;
    dst.data[di] = Math.round(r * a + dst.data[di] * (1 - a));
    dst.data[di + 1] = Math.round(g * a + dst.data[di + 1] * (1 - a));
    dst.data[di + 2] = Math.round(b * a + dst.data[di + 2] * (1 - a));
    dst.data[di + 3] = 255;
  }
}

function fillRectPng(
  dst: PNG,
  x0: number,
  y0: number,
  w: number,
  h: number,
  rgb: [number, number, number],
  alpha = 255,
): void {
  for (let y = y0; y < y0 + h; y++) {
    for (let x = x0; x < x0 + w; x++) {
      setPx(dst, x, y, rgb[0], rgb[1], rgb[2], alpha);
    }
  }
}

function drawSmallText(
  dst: PNG,
  x0: number,
  y0: number,
  text: string,
  rgb: [number, number, number] = [255, 255, 255],
  scale = 1,
): void {
  let cx = x0;
  for (const ch of text) {
    const mask = GLYPHS_3X5[ch];
    if (mask !== undefined) {
      for (let gy = 0; gy < 5; gy++) {
        for (let gx = 0; gx < 3; gx++) {
          const bit = (mask >> ((4 - gy) * 3 + (2 - gx))) & 1;
          if (bit) {
            fillRectPng(dst, cx + gx * scale, y0 + gy * scale, scale, scale, rgb);
          }
        }
      }
    }
    cx += 4 * scale;
  }
}

/** src 시트의 48×48 영역을 dst 의 (dx,dy) 에 tilePx 크기로 최근접 샘플링 + 알파 블렌드. */
function blitTile(
  dst: PNG,
  dx: number,
  dy: number,
  sheet: PNG,
  sr: SheetRect,
  tilePx: number,
): void {
  for (let py = 0; py < tilePx; py++) {
    const sy = sr.sy + Math.floor((py * SRC_TILE) / tilePx);
    for (let px = 0; px < tilePx; px++) {
      const sx = sr.sx + Math.floor((px * SRC_TILE) / tilePx);
      const si = (sy * sheet.width + sx) * 4;
      const a = sheet.data[si + 3] / 255;
      if (a <= 0) continue;
      const di = ((dy + py) * dst.width + (dx + px)) * 4;
      dst.data[di] = Math.round(sheet.data[si] * a + dst.data[di] * (1 - a));
      dst.data[di + 1] = Math.round(sheet.data[si + 1] * a + dst.data[di + 1] * (1 - a));
      dst.data[di + 2] = Math.round(sheet.data[si + 2] * a + dst.data[di + 2] * (1 - a));
      dst.data[di + 3] = 255;
    }
  }
}

function drawBorder(
  dst: PNG,
  dx: number,
  dy: number,
  tilePx: number,
  rgb: [number, number, number],
): void {
  const thick = Math.max(1, Math.floor(tilePx / 8));
  for (let py = 0; py < tilePx; py++) {
    for (let px = 0; px < tilePx; px++) {
      const onEdge = px < thick || py < thick || px >= tilePx - thick || py >= tilePx - thick;
      if (!onEdge) continue;
      setPx(dst, dx + px, dy + py, rgb[0], rgb[1], rgb[2]);
    }
  }
}

export function renderPreview(store: Store, map: MvMap, opts: PreviewOpts): Buffer {
  const a5Sheet = loadSheet(store, 'Lore_A5.png');
  const bSheet = loadSheet(store, 'Lore_B.png');
  const a5Count = a5CountFromSize(a5Sheet.width, a5Sheet.height);

  const marginLeft = opts.coords ? 20 : 0;
  const marginTop = opts.coords ? 14 : 0;
  const outW = marginLeft + opts.w * opts.tilePx;
  const outH = marginTop + opts.h * opts.tilePx;
  if (outW * outH > 16_000_000) {
    throw new StoreError(
      400,
      `출력 이미지가 너무 큼 (${outW}×${outH})`,
      'tile 을 줄이거나 x/y/w/h 로 영역을 좁힐 것 (픽셀 수 1600만 이하)',
    );
  }
  const out = new PNG({ width: outW, height: outH });
  fillRectPng(out, 0, 0, outW, outH, [20, 22, 28]);

  const evTypeGrid = opts.events ? eventActionGrid(map) : null;

  for (let ty = 0; ty < opts.h; ty++) {
    const my = opts.y + ty;
    for (let tx = 0; tx < opts.w; tx++) {
      const mx = opts.x + tx;
      const dx = marginLeft + tx * opts.tilePx;
      const dy = marginTop + ty * opts.tilePx;
      if (mx < 0 || my < 0 || mx >= map.width || my >= map.height) continue;

      // L0 지면 (Lore_A5, 다중 페이지)
      const ground = a5Rect(getTile(map, 0, mx, my), a5Count);
      if (ground) blitTile(out, dx, dy, a5Sheet, ground, opts.tilePx);

      // L1 바닥 장식(ixDecor) + L2 obj0 + L3 obj1 — 모두 Lore_B 시트
      for (const z of [1, 2, 3]) {
        const v = getTile(map, z, mx, my);
        if (v > 0) {
          const r = bRect(v);
          if (r) blitTile(out, dx, dy, bSheet, r, opts.tilePx);
        }
      }

      if (opts.night) {
        const s = getTile(map, 4, mx, my);
        if (s > 0) {
          const lightBit =
            opts.playerX !== null && opts.playerY !== null
              ? lightBitFor(mx, my, opts.playerX, opts.playerY, opts.sight)
              : 0;
          const ix = shadowIx(s, lightBit);
          if (ix > 0) {
            const r = bRect(B_SHADOW_BASE + ix);
            if (r) {
              blitTile(out, dx, dy, bSheet, r, opts.tilePx);
              if (!opts.moonlight && ix === 15) blitTile(out, dx, dy, bSheet, r, opts.tilePx);
            }
          }
        }
      }

      // Lore2026 의 상호작용·이벤트 칸 표시 (events[] + L5 region 1..4 + B 시트 NPC/표지판/문)
      if (opts.events && evTypeGrid) {
        const act = unitAction(
          getTile(map, 0, mx, my),
          getTile(map, 2, mx, my),
          getTile(map, 3, mx, my),
          getTile(map, 5, mx, my),
          evTypeGrid.get(my * map.width + mx) ?? null,
        );
        if (act === ACTION_TALK || act === ACTION_SIGN || act === ACTION_EVENT || act === ACTION_ENTER) {
          drawBorder(out, dx, dy, opts.tilePx, ACTION_BORDER_RGB[act]);
        }
      }
    }
  }

  // 격자선 (5칸마다 더 밝게 표시해 좌표 세기 보조)
  if (opts.grid && opts.tilePx >= 6) {
    for (let tx = 0; tx <= opts.w; tx++) {
      const major = (opts.x + tx) % 5 === 0;
      const x = Math.min(outW - 1, marginLeft + tx * opts.tilePx);
      fillRectPng(out, x, marginTop, 1, opts.h * opts.tilePx, [255, 255, 255], major ? 85 : 28);
    }
    for (let ty = 0; ty <= opts.h; ty++) {
      const major = (opts.y + ty) % 5 === 0;
      const y = Math.min(outH - 1, marginTop + ty * opts.tilePx);
      fillRectPng(out, marginLeft, y, opts.w * opts.tilePx, 1, [255, 255, 255], major ? 85 : 28);
    }
  }

  // 상단·좌측 좌표 눈금자 (0-based 맵 좌표 출력)
  if (opts.coords) {
    const step = opts.tilePx >= 24 ? 1 : opts.tilePx >= 10 ? 5 : 10;
    for (let tx = 0; tx < opts.w; tx++) {
      const mx = opts.x + tx;
      if (mx % step !== 0 && tx !== 0) continue;
      const dx = marginLeft + tx * opts.tilePx;
      drawSmallText(out, dx + 1, 3, String(mx), [210, 220, 240], 1);
      fillRectPng(out, dx, marginTop - 3, 1, 3, [140, 160, 200]);
    }
    for (let ty = 0; ty < opts.h; ty++) {
      const my = opts.y + ty;
      if (my % step !== 0 && ty !== 0) continue;
      const dy = marginTop + ty * opts.tilePx;
      const label = String(my);
      const textW = label.length * 4 - 1;
      drawSmallText(out, Math.max(1, marginLeft - textW - 3), dy + 2, label, [210, 220, 240], 1);
      fillRectPng(out, marginLeft - 2, dy, 2, 1, [140, 160, 200]);
    }
  }

  if (opts.night && opts.playerX !== null && opts.playerY !== null) {
    const tx = opts.playerX - opts.x;
    const ty = opts.playerY - opts.y;
    if (tx >= 0 && ty >= 0 && tx < opts.w && ty < opts.h) {
      drawBorder(out, marginLeft + tx * opts.tilePx, marginTop + ty * opts.tilePx, opts.tilePx, [255, 208, 64]);
    }
  }

  return PNG.sync.write(out);
}

/** 단일 타일 PNG (48×48) — AI 가 특정 타일의 생김새를 확인하는 용도. */
export function renderTile(store: Store, kind: 'a5' | 'b', id: number): Buffer {
  const sheet = loadSheet(store, kind === 'a5' ? 'Lore_A5.png' : 'Lore_B.png');
  const a5Count = kind === 'a5' ? a5CountFromSize(sheet.width, sheet.height) : 0;
  const r = kind === 'a5' ? a5Rect(id, a5Count) : bRect(id);
  if (!r) {
    throw new StoreError(
      400,
      `잘못된 타일 id: ${kind} ${id}`,
      kind === 'a5' ? `a5 는 0~${a5Count - 1}` : 'b 는 1~255',
    );
  }
  const out = new PNG({ width: SRC_TILE, height: SRC_TILE });
  blitTile(out, 0, 0, sheet, r, SRC_TILE);
  return PNG.sync.write(out);
}

/**
 * 번호표가 찍힌 팔레트 컨택트 시트 PNG (한 장으로 전체 타일 번호와 생김새 확인).
 * - kind === 'tile': 특정 맵의 원작 타일(0..55) 합성 미리보기 + 번호 + 하단 액션 색 띠
 * - kind === 'a5': Lore_A5 타일 시트 (page 지정 시 해당 128칸 페이지만, 미지정 시 전체) + 번호
 * - kind === 'b': Lore_B 오브젝트 시트 (1..255) + 번호
 */
export function renderPaletteSheet(
  store: Store,
  opts:
    | { kind: 'tile'; tiles: ResolvedLoreTile[] }
    | { kind: 'a5'; page: number | null }
    | { kind: 'b' },
): Buffer {
  const a5Sheet = loadSheet(store, 'Lore_A5.png');
  const bSheet = loadSheet(store, 'Lore_B.png');
  const a5Count = a5CountFromSize(a5Sheet.width, a5Sheet.height);
  const cell = 48;

  if (opts.kind === 'tile') {
    const items = opts.tiles;
    if (items.length === 0) {
      throw new StoreError(400, '이 맵에는 원작 타일 팔레트 정보가 없습니다.', 'kind=a5 또는 kind=b 를 사용할 것');
    }
    const cols = 8;
    const rows = Math.ceil(items.length / cols);
    const out = new PNG({ width: cols * cell, height: rows * cell });
    fillRectPng(out, 0, 0, out.width, out.height, [20, 22, 28]);

    items.forEach((t, idx) => {
      const dx = (idx % cols) * cell;
      const dy = Math.floor(idx / cols) * cell;
      const gr = a5Rect(t.a5, a5Count);
      if (gr) blitTile(out, dx, dy, a5Sheet, gr, cell);
      for (const bid of [t.decor, t.obj0, t.obj1]) {
        if (bid > 0) {
          const br = bRect(bid);
          if (br) blitTile(out, dx, dy, bSheet, br, cell);
        }
      }
      // 하단 4px 액션 색상 띠
      const barRgb = ACTION_BORDER_RGB[t.actionCode] ?? [140, 140, 140];
      fillRectPng(out, dx, dy + cell - 4, cell, 4, barRgb, 220);

      // 좌상단 번호 배지 (기본 바닥이면 '*' 표시 추가)
      const label = t.isDefault ? `${t.tile}*` : String(t.tile);
      fillRectPng(out, dx, dy, label.length * 4 + 3, 8, [0, 0, 0], 190);
      drawSmallText(out, dx + 2, dy + 2, label, t.isDefault ? [255, 220, 80] : [255, 255, 255], 1);
    });
    return PNG.sync.write(out);
  }

  if (opts.kind === 'a5') {
    const totalPages = Math.ceil(a5Count / A5_PAGE);
    let startIdx = 0;
    let count = a5Count;
    if (opts.page !== null) {
      if (!Number.isInteger(opts.page) || opts.page < 0 || opts.page >= totalPages) {
        throw new StoreError(400, `a5 page 범위 밖: ${opts.page}`, `0~${totalPages - 1} (또는 생략하여 전체 조회)`);
      }
      startIdx = opts.page * A5_PAGE;
      count = Math.min(A5_PAGE, a5Count - startIdx);
    }
    const cols = A5_COLS;
    const rows = Math.ceil(count / cols);
    const out = new PNG({ width: cols * cell, height: rows * cell });
    fillRectPng(out, 0, 0, out.width, out.height, [0, 0, 0]);
    for (let i = 0; i < count; i++) {
      const id = startIdx + i;
      const dx = (i % cols) * cell;
      const dy = Math.floor(i / cols) * cell;
      const r = a5Rect(id, a5Count);
      if (r) blitTile(out, dx, dy, a5Sheet, r, cell);
      const label = String(id);
      fillRectPng(out, dx, dy, label.length * 4 + 3, 8, [0, 0, 0], 185);
      drawSmallText(out, dx + 2, dy + 2, label, [255, 255, 255], 1);
    }
    return PNG.sync.write(out);
  }

  // kind === 'b' (16열 × 16행, 좌반 0..127 / 우반 128..255)
  const cols = 16;
  const rows = 16;
  const out = new PNG({ width: cols * cell, height: rows * cell });
  fillRectPng(out, 0, 0, out.width, out.height, [18, 20, 26]);
  for (let id = 1; id < B_COUNT; id++) {
    const r = bRect(id);
    if (!r) continue;
    const col = id < 128 ? id % 8 : 8 + ((id - 128) % 8);
    const row = id < 128 ? Math.floor(id / 8) : Math.floor((id - 128) / 8);
    const dx = col * cell;
    const dy = row * cell;
    blitTile(out, dx, dy, bSheet, r, cell);
    const label = String(id);
    fillRectPng(out, dx, dy, label.length * 4 + 3, 8, [0, 0, 0], 185);
    drawSmallText(out, dx + 2, dy + 2, label, id >= 240 ? [255, 160, 160] : [255, 255, 255], 1);
  }
  return PNG.sync.write(out);
}
