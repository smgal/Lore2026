import {
  SaveConflictError,
  createNewMap,
  fetchMap,
  fetchMapList,
  fetchRev,
  resolveMapInfosByFile,
  saveMap,
  type MapInfoEntry,
  type MapListEntry,
} from './api';
import { EventsPanel } from './events_panel';
import {
  EVENT_LAYER,
  LAYER_META,
  LORE_TILE_LAYER,
  eventActionGrid,
  eventAt,
  getTile,
  normalizeData,
  resizeMap,
  serializeMv,
} from './mvmap';
import { PalettePanel } from './palette';
import { Renderer, TILE } from './renderer';
import { EditorState, type Tool } from './state';
import { A5_BASE, ACTION_NAMES, Tilesets, a5Index, unitAction } from './tilesets';
import {
  decodeLoreTileAt,
  defaultTileForType,
  resolveLoreTile,
  type LoreMapType,
  type ResolvedLoreTile,
} from './tiletable';

const $ = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;

const state = new EditorState();
const tilesets = new Tilesets();
let infoByFile = new Map<string, MapInfoEntry>();

const canvas = $<HTMLCanvasElement>('mapCanvas');
const renderer = new Renderer(canvas, state, tilesets);
const palette = new PalettePanel(
  $('paletteRoot'),
  $('paletteTitle'),
  state,
  tilesets,
  () => renderer.requestRender(),
);
const eventsPanel = new EventsPanel($('eventsRoot'), state, mutateWithSnapshot, () =>
  renderer.requestRender(),
);

// ── 유틸 ────────────────────────────────────────────────────────────

function mutateWithSnapshot(fn: () => void): void {
  const before = state.takeSnapshot();
  fn();
  state.commitSnapshot(before);
  renderer.markTilesDirty();
  renderer.requestRender();
  refreshToolbar();
  refreshMapInfo();
}

function applyHistory(dir: 'undo' | 'redo'): void {
  if (dir === 'undo') state.undo();
  else state.redo();
  renderer.markTilesDirty();
  renderer.requestRender();
  refreshToolbar();
  refreshMapInfo();
  if (state.isEventMode) eventsPanel.refresh();
}

function paintValueForLayer(z: number): number {
  if (z === 0) return A5_BASE + state.selA5;
  if (z === 1 || z === 2 || z === 3) return state.selB;
  if (z === 4) return state.selShadow;
  return state.selRegion;
}

function resolveCurrentLoreStamp(erase: boolean): ResolvedLoreTile | null {
  const pal = state.currentLorePalette();
  if (pal.length === 0) return null;
  if (erase) {
    return pal.find((p) => p.isDefault) ?? resolveLoreTile(state.tileTable, state.mapInfo?.name ?? null, 0, state.fallbackMeta, false);
  }
  return pal.find((p) => p.tile === state.selLoreTile) ?? pal[0];
}

function tileFromMouse(e: PointerEvent | WheelEvent): { x: number; y: number } {
  const rect = canvas.getBoundingClientRect();
  const ts = TILE * state.zoom;
  return {
    x: Math.floor((e.clientX - rect.left - state.panX) / ts),
    y: Math.floor((e.clientY - rect.top - state.panY) / ts),
  };
}

// ── 툴바 / 레이어 / 상태바 갱신 ──────────────────────────────────────

function refreshToolbar(): void {
  $('dirtyDot').classList.toggle('on', state.dirty);
  ($('undoBtn') as HTMLButtonElement).disabled = !state.canUndo;
  ($('redoBtn') as HTMLButtonElement).disabled = !state.canRedo;
  document.querySelectorAll<HTMLButtonElement>('.toolBtn').forEach((b) => {
    b.classList.toggle('active', b.dataset.tool === state.tool);
  });
  $('zoomLabel').textContent = `${Math.round(state.zoom * 100)}%`;
  ($('moonChk') as HTMLInputElement).checked = state.moonlight;
  $('nightOpts').classList.toggle('hidden', !state.night);
  $('sightOpts').classList.toggle('hidden', !state.lightPreview);
}

function selectLayer(z: number): void {
  state.activeLayer = z;
  refreshLayerList();
  palette.refresh();
  $('eventsSection').classList.toggle('hidden', !state.isEventMode);
  if (state.isEventMode) eventsPanel.refresh();
  renderer.requestRender();
  updateHint();
}

function refreshLayerList(): void {
  const root = $('layerList');
  root.innerHTML = '';

  const hasLoreTiles = state.currentLorePalette().length > 0;
  if (hasLoreTiles) {
    const row = document.createElement('div');
    row.className = 'layerRow' + (state.activeLayer === LORE_TILE_LAYER ? ' active' : '');
    const badge = document.createElement('span');
    badge.className = 'eye';
    badge.textContent = '★';
    badge.title = '원작 타일 통합 편집 (L0+L1+L2+L3+L5 동시 기록)';
    const name = document.createElement('span');
    name.textContent = '원작 타일 (0~55 통합) [0 / T]';
    row.append(badge, name);
    row.onclick = () => selectLayer(LORE_TILE_LAYER);
    root.appendChild(row);
  }

  for (const meta of LAYER_META) {
    root.appendChild(
      layerRow(meta.z, `${meta.label} [${meta.z + 1}]`, state.layerVisible[meta.z], (v) => {
        state.layerVisible[meta.z] = v;
        if (meta.z <= 3) renderer.markTilesDirty();
        renderer.requestRender();
      }),
    );
  }
  root.appendChild(
    layerRow(EVENT_LAYER, '이벤트 [7]', state.showEvents, (v) => {
      state.showEvents = v;
      renderer.requestRender();
    }),
  );
}

function layerRow(
  z: number,
  label: string,
  visible: boolean,
  onVisible: (v: boolean) => void,
): HTMLElement {
  const row = document.createElement('div');
  row.className = 'layerRow' + (state.activeLayer === z ? ' active' : '');
  const eye = document.createElement('span');
  eye.className = 'eye';
  eye.textContent = visible ? '👁' : '▢';
  eye.title = '표시 켜기/끄기';
  eye.onclick = (e) => {
    e.stopPropagation();
    onVisible(!visible);
    refreshLayerList();
  };
  const name = document.createElement('span');
  name.textContent = label;
  row.append(eye, name);
  row.onclick = () => selectLayer(z);
  return row;
}

function updateStatus(): void {
  const map = state.map;
  const { hoverX: x, hoverY: y } = state;
  if (!map || x < 0 || y < 0 || x >= map.width || y >= map.height) {
    $('posSpan').textContent = '(-, -)';
    $('valsSpan').textContent = '';
    $('actionSpan').textContent = '';
    return;
  }
  $('posSpan').textContent = `(${x}, ${y}) [CM2: ${x + 1}, ${y + 1}]`;
  const ev = eventAt(map, x, y);
  const evType = ev ? evTypeForAction(ev.name) : null;

  const loreTile = decodeLoreTileAt(
    state.tileTable,
    map,
    x,
    y,
    state.mapInfo?.name ?? null,
    evType,
    state.fallbackMeta,
  );

  const vals: string[] = [];
  if (loreTile >= 0) vals.push(`타일#${loreTile}`);
  for (let z = 0; z < 6; z++) {
    const v = getTile(map, z, x, y);
    if (z === 0) vals.push(`L0:${v >= A5_BASE ? `A5#${a5Index(v)}` : v}`);
    else vals.push(`L${z}:${v}`);
  }
  $('valsSpan').textContent = vals.join(' ');

  const action = unitAction(
    getTile(map, 0, x, y),
    getTile(map, 2, x, y),
    getTile(map, 3, x, y),
    getTile(map, 5, x, y),
    evType,
  );
  $('actionSpan').textContent =
    `액션: ${ACTION_NAMES[action]}` + (ev ? ` | 이벤트: ${ev.name}` : '');
}

function evTypeForAction(name: string): string | null {
  for (const t of ['TALK', 'ENTER', 'SIGN']) if (name.startsWith(t)) return t;
  if (name.startsWith('EVENT') || name.startsWith('EVT')) return 'EVENT';
  return null;
}

function updateHint(): void {
  const hint = state.isEventMode
    ? '클릭: 이벤트 선택 / 선택 후 빈 타일 클릭: 이동'
    : '우클릭: 지우기(기본바닥) · Alt+클릭: 스포이드 · Space/휠클릭 드래그: 이동 · Ctrl+휠: 줌' +
      (state.night && state.lightPreview ? ' · Ctrl+클릭: 광원 위치' : '');
  $('hintSpan').textContent = hint;
}

// ── 그리기 도구 ──────────────────────────────────────────────────────

let painting: { erase: boolean } | null = null;
let panDrag: { sx: number; sy: number; panX: number; panY: number } | null = null;
let spaceDown = false;
let rectButton: number | null = null;

function paintAt(x: number, y: number, erase: boolean): void {
  if (state.isLoreTileMode) {
    const entry = resolveCurrentLoreStamp(erase);
    if (!entry) return;
    if (state.applyLoreTile(x, y, entry)) {
      renderer.markTilesDirty();
      renderer.requestRender();
      refreshToolbar();
    }
    return;
  }
  const z = state.activeLayer;
  const value = erase ? (z === 0 ? A5_BASE : 0) : paintValueForLayer(z);
  if (state.applyTile(z, x, y, value)) {
    if (z <= 3) renderer.markTilesDirty();
    renderer.requestRender();
    refreshToolbar();
  }
}

function floodFill(x: number, y: number, erase: boolean): void {
  const map = state.map;
  if (!map || x < 0 || y < 0 || x >= map.width || y >= map.height) return;

  if (state.isLoreTileMode) {
    const entry = resolveCurrentLoreStamp(erase);
    if (!entry) return;
    const pal = state.currentLorePalette();
    const evGrid = eventActionGrid(map);
    const startTile = decodeLoreTileAt(
      state.tileTable,
      map,
      x,
      y,
      state.mapInfo?.name ?? null,
      evGrid.get(y * map.width + x) ?? null,
      state.fallbackMeta,
      pal,
    );
    if (startTile === entry.tile) return;
    const sigOf = (cx: number, cy: number) =>
      startTile >= 0
        ? String(
            decodeLoreTileAt(
              state.tileTable,
              map,
              cx,
              cy,
              state.mapInfo?.name ?? null,
              evGrid.get(cy * map.width + cx) ?? null,
              state.fallbackMeta,
              pal,
            ),
          )
        : `${getTile(map, 0, cx, cy)}:${getTile(map, 2, cx, cy)}:${getTile(map, 3, cx, cy)}:${getTile(map, 5, cx, cy)}`;
    const targetSig = sigOf(x, y);
    state.beginStroke();
    const stack = [[x, y]];
    const seen = new Set<number>([y * map.width + x]);
    while (stack.length > 0) {
      const [cx, cy] = stack.pop()!;
      state.applyLoreTile(cx, cy, entry);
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
    state.endStroke();
    renderer.markTilesDirty();
    renderer.requestRender();
    refreshToolbar();
    return;
  }

  const z = state.activeLayer;
  const target = getTile(map, z, x, y);
  const value = erase ? (z === 0 ? A5_BASE : 0) : paintValueForLayer(z);
  if (target === value) return;
  state.beginStroke();
  const stack = [[x, y]];
  const seen = new Set<number>([y * map.width + x]);
  while (stack.length > 0) {
    const [cx, cy] = stack.pop()!;
    state.applyTile(z, cx, cy, value);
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
  state.endStroke();
  if (z <= 3) renderer.markTilesDirty();
  renderer.requestRender();
  refreshToolbar();
}

function applyRect(erase: boolean): void {
  if (!state.rectStart || !state.rectEnd) return;
  const x0 = Math.min(state.rectStart.x, state.rectEnd.x);
  const y0 = Math.min(state.rectStart.y, state.rectEnd.y);
  const x1 = Math.max(state.rectStart.x, state.rectEnd.x);
  const y1 = Math.max(state.rectStart.y, state.rectEnd.y);

  state.beginStroke();
  if (state.isLoreTileMode) {
    const entry = resolveCurrentLoreStamp(erase);
    if (entry) {
      for (let y = y0; y <= y1; y++) {
        for (let x = x0; x <= x1; x++) state.applyLoreTile(x, y, entry);
      }
    }
  } else {
    const z = state.activeLayer;
    const value = erase ? (z === 0 ? A5_BASE : 0) : paintValueForLayer(z);
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) state.applyTile(z, x, y, value);
    }
  }
  state.endStroke();
  const touchedTiles = state.isLoreTileMode || state.activeLayer <= 3;
  state.rectStart = null;
  state.rectEnd = null;
  if (touchedTiles) renderer.markTilesDirty();
  renderer.requestRender();
  refreshToolbar();
}

function pick(x: number, y: number): void {
  const map = state.map;
  if (!map || x < 0 || y < 0 || x >= map.width || y >= map.height) return;

  if (state.isLoreTileMode) {
    const ev = eventAt(map, x, y);
    const t = decodeLoreTileAt(
      state.tileTable,
      map,
      x,
      y,
      state.mapInfo?.name ?? null,
      ev ? evTypeForAction(ev.name) : null,
      state.fallbackMeta,
    );
    if (t >= 0) {
      state.selLoreTile = t;
      palette.refresh();
      return;
    }
    // 원작 표 밖의 커스텀 타일이면 L0 A5 스포이드로 전환
    state.activeLayer = 0;
    refreshLayerList();
  }

  const z = state.activeLayer;
  const v = getTile(map, z, x, y);
  if (z === 0) state.selA5 = Math.max(0, Math.min(tilesets.a5Count - 1, a5Index(v)));
  else if (z <= 3) state.selB = Math.max(0, Math.min(255, v));
  else if (z === 4) state.selShadow = Math.max(0, Math.min(15, v));
  else state.selRegion = Math.max(0, Math.min(255, v));
  palette.refresh();
}

// ── 캔버스 입력 ──────────────────────────────────────────────────────

canvas.addEventListener('contextmenu', (e) => e.preventDefault());

canvas.addEventListener('pointerdown', (e) => {
  canvas.setPointerCapture(e.pointerId);
  const map = state.map;
  if (!map) return;

  if (painting || panDrag || state.rectStart) return;

  if (e.button === 1 || (e.button === 0 && spaceDown)) {
    panDrag = { sx: e.clientX, sy: e.clientY, panX: state.panX, panY: state.panY };
    canvas.classList.add('panning');
    return;
  }

  const { x, y } = tileFromMouse(e);

  if ((e.button === 0 || e.button === 2) && e.ctrlKey && state.night && state.lightPreview) {
    if (x >= 0 && y >= 0 && x < map.width && y < map.height) {
      state.playerX = x;
      state.playerY = y;
      renderer.requestRender();
    }
    return;
  }

  if (state.isEventMode) {
    if (e.button !== 0 || x < 0 || y < 0 || x >= map.width || y >= map.height) return;
    const ev = eventAt(map, x, y);
    if (ev) {
      state.selectedEventId = ev.id;
      eventsPanel.refresh();
      renderer.requestRender();
    } else if (state.selectedEventId !== null && map.events[state.selectedEventId]) {
      mutateWithSnapshot(() => {
        const sel = map.events[state.selectedEventId!]!;
        sel.x = x;
        sel.y = y;
      });
      eventsPanel.refresh();
    }
    return;
  }

  if (e.button === 0 && (e.altKey || state.tool === 'picker')) {
    pick(x, y);
    return;
  }

  const erase = e.button === 2 || state.tool === 'eraser';

  if (state.tool === 'fill' && !erase) {
    floodFill(x, y, false);
    return;
  }
  if (state.tool === 'rect' && (e.button === 0 || e.button === 2)) {
    state.rectStart = { x, y };
    state.rectEnd = { x, y };
    rectButton = e.button;
    renderer.requestRender();
    return;
  }
  if (e.button === 0 || e.button === 2) {
    painting = { erase };
    state.beginStroke();
    paintAt(x, y, erase);
  }
});

canvas.addEventListener('pointermove', (e) => {
  if (panDrag) {
    state.panX = panDrag.panX + (e.clientX - panDrag.sx);
    state.panY = panDrag.panY + (e.clientY - panDrag.sy);
    renderer.requestRender();
    return;
  }
  const { x, y } = tileFromMouse(e);
  if (x !== state.hoverX || y !== state.hoverY) {
    state.hoverX = x;
    state.hoverY = y;
    updateStatus();
    renderer.requestRender();
  }
  if (painting) {
    paintAt(x, y, painting.erase);
  } else if (state.rectStart) {
    state.rectEnd = { x, y };
    renderer.requestRender();
  }
});

window.addEventListener('pointerup', (e) => {
  if (panDrag) {
    panDrag = null;
    canvas.classList.remove('panning');
    return;
  }
  if (painting) {
    state.endStroke();
    painting = null;
    refreshToolbar();
  }
  if (state.rectStart && (rectButton === null || e.button === rectButton)) {
    applyRect(rectButton === 2);
    rectButton = null;
  }
});

canvas.addEventListener('pointerleave', () => {
  state.hoverX = -1;
  state.hoverY = -1;
  updateStatus();
  renderer.requestRender();
});

canvas.addEventListener(
  'wheel',
  (e) => {
    e.preventDefault();
    if (e.ctrlKey || e.metaKey) {
      const rect = canvas.getBoundingClientRect();
      const mx = e.clientX - rect.left;
      const my = e.clientY - rect.top;
      const oldZoom = state.zoom;
      const dir = e.deltaY < 0 ? 1 : -1;
      setZoom(dir > 0 ? nextZoom(oldZoom) : prevZoom(oldZoom), mx, my);
    } else {
      state.panX -= e.deltaX;
      state.panY -= e.deltaY;
      renderer.requestRender();
    }
  },
  { passive: false },
);

const ZOOM_LEVELS = [0.25, 0.5, 0.75, 1, 1.5, 2, 3];

function nextZoom(z: number): number {
  return ZOOM_LEVELS.find((v) => v > z + 1e-6) ?? z;
}

function prevZoom(z: number): number {
  return [...ZOOM_LEVELS].reverse().find((v) => v < z - 1e-6) ?? z;
}

function setZoom(newZoom: number, anchorX?: number, anchorY?: number): void {
  if (newZoom === state.zoom) return;
  const ax = anchorX ?? canvas.clientWidth / 2;
  const ay = anchorY ?? canvas.clientHeight / 2;
  const scale = newZoom / state.zoom;
  state.panX = ax - (ax - state.panX) * scale;
  state.panY = ay - (ay - state.panY) * scale;
  state.zoom = newZoom;
  refreshToolbar();
  renderer.requestRender();
}

// ── 키보드 ──────────────────────────────────────────────────────────

const TOOL_KEYS: Record<string, Tool> = {
  b: 'pencil',
  r: 'rect',
  f: 'fill',
  i: 'picker',
  x: 'eraser',
};

window.addEventListener('keydown', (e) => {
  const target = e.target as HTMLElement;
  if (target.tagName === 'INPUT' || target.tagName === 'TEXTAREA' || target.tagName === 'SELECT') {
    return;
  }
  if (($('newMapDialog') as HTMLDialogElement).open) return;

  if (e.code === 'Space') {
    spaceDown = true;
    canvas.classList.add('panning');
    e.preventDefault();
    return;
  }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') {
    e.preventDefault();
    void doSave();
    return;
  }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
    e.preventDefault();
    applyHistory(e.shiftKey ? 'redo' : 'undo');
    return;
  }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'y') {
    e.preventDefault();
    applyHistory('redo');
    return;
  }
  if ((e.key === '0' || e.key.toLowerCase() === 't') && !e.ctrlKey && !e.metaKey) {
    if (state.currentLorePalette().length > 0) {
      selectLayer(LORE_TILE_LAYER);
      return;
    }
  }
  if (e.key >= '1' && e.key <= '7') {
    selectLayer(Number(e.key) - 1);
    return;
  }
  const tool = TOOL_KEYS[e.key.toLowerCase()];
  if (tool && !e.ctrlKey && !e.metaKey) {
    state.tool = tool;
    refreshToolbar();
    return;
  }
  if (e.key.toLowerCase() === 'g') {
    state.showGrid = !state.showGrid;
    ($('gridChk') as HTMLInputElement).checked = state.showGrid;
    renderer.requestRender();
    return;
  }
  if (e.key.toLowerCase() === 'n') {
    state.night = !state.night;
    ($('nightChk') as HTMLInputElement).checked = state.night;
    refreshToolbar();
    renderer.requestRender();
    updateHint();
  }
});

window.addEventListener('keyup', (e) => {
  if (e.code === 'Space') {
    spaceDown = false;
    if (!panDrag) canvas.classList.remove('panning');
  }
});

// ── 저장 / 로드 ─────────────────────────────────────────────────────

async function doSave(force = false): Promise<void> {
  const map = state.map;
  if (!map || !state.fileName) return;
  try {
    state.rev = await saveMap(state.fileName, serializeMv(map), state.rev, force);
    state.dirty = false;
    refreshToolbar();
    updateHint();
    flashStatus(`저장됨: ${state.fileName}`);
  } catch (e) {
    if (e instanceof SaveConflictError) {
      if (confirm('파일이 외부(AI API 등)에서 변경됐습니다.\n외부 변경을 버리고 이 화면의 내용으로 덮어쓸까요?')) {
        await doSave(true);
      }
      return;
    }
    alert(String(e));
  }
}

function flashStatus(msg: string): void {
  const span = $('hintSpan');
  span.textContent = msg;
  setTimeout(() => {
    if (span.textContent === msg) updateHint();
  }, 2500);
}

async function loadMapFile(file: string): Promise<void> {
  if (state.dirty && !confirm('저장하지 않은 변경이 있습니다. 버리고 다른 맵을 열까요?')) {
    ($('mapSelect') as HTMLSelectElement).value = state.fileName;
    return;
  }
  const { map, rev } = await fetchMap(file);
  normalizeData(map);
  if (!Array.isArray(map.events)) map.events = [];
  state.resetForNewMap(map, file, infoByFile.get(file) ?? null);
  state.rev = rev;
  try {
    localStorage.setItem('lore.lastMap', file);
  } catch {
    // localStorage 불가 환경은 무시
  }
  renderer.markTilesDirty();
  refreshMapInfo();
  refreshLayerList();
  palette.refresh();
  eventsPanel.refresh();
  $('eventsSection').classList.toggle('hidden', !state.isEventMode);
  refreshToolbar();
  renderer.requestRender();
  updateHint();
}

async function reloadFromDisk(): Promise<void> {
  const file = state.fileName;
  if (!file) return;
  const kept = {
    panX: state.panX,
    panY: state.panY,
    playerX: state.playerX,
    playerY: state.playerY,
    selectedEventId: state.selectedEventId,
    activeLayer: state.activeLayer,
    selLoreTile: state.selLoreTile,
  };
  const { map, rev } = await fetchMap(file);
  normalizeData(map);
  if (!Array.isArray(map.events)) map.events = [];
  state.resetForNewMap(map, file, infoByFile.get(file) ?? null);
  state.rev = rev;
  state.panX = kept.panX;
  state.panY = kept.panY;
  state.activeLayer = kept.activeLayer;
  state.selLoreTile = kept.selLoreTile;
  state.playerX = Math.min(kept.playerX, map.width - 1);
  state.playerY = Math.min(kept.playerY, map.height - 1);
  if (kept.selectedEventId !== null && map.events[kept.selectedEventId]) {
    state.selectedEventId = kept.selectedEventId;
  }
  renderer.markTilesDirty();
  refreshMapInfo();
  refreshLayerList();
  palette.refresh();
  if (state.isEventMode) eventsPanel.refresh();
  refreshToolbar();
  renderer.requestRender();
  flashStatus('외부 변경 반영됨 (AI API)');
}

function hasPendingInput(): boolean {
  const el = document.activeElement as HTMLElement | null;
  if (!el) return false;
  const tag = el.tagName;
  if (tag !== 'INPUT' && tag !== 'TEXTAREA' && tag !== 'SELECT') return false;
  return el.closest('#sidebar') !== null || el.closest('#newMapDialog') !== null;
}

let pollBusy = false;
setInterval(() => {
  void (async () => {
    if (pollBusy || !state.map || !state.fileName) return;
    if (painting || panDrag || state.rectStart || hasPendingInput()) return;
    pollBusy = true;
    try {
      const rev = await fetchRev(state.fileName);
      if (rev !== state.rev) {
        if (state.dirty) {
          $('hintSpan').textContent = '⚠ 파일이 외부에서 변경됨 — 저장 시 확인창이 뜹니다';
        } else {
          await reloadFromDisk();
        }
      }
    } catch {
      // 일시 오류 무시
    } finally {
      pollBusy = false;
    }
  })();
}, 2000);

function refreshMapInfo(): void {
  const map = state.map;
  if (!map) return;
  const evCount = map.events.filter(Boolean).length;
  $('mapInfo').textContent = `${state.fileName} · ${map.width}×${map.height} · JSON 이벤트 ${evCount}`;
  const info = state.mapInfo;
  if (info) {
    $('loreMetaInfo').textContent =
      `이름: ${info.name} (${info.episode ?? '?'}부 · ${info.type ?? '-'} · 기본타일 ${info.default ?? '-'})` +
      (info.cm2 ? `\n대본: assets/${info.cm2}` : '');
  } else {
    $('loreMetaInfo').textContent = 'MapInfos.json 미등록 맵';
  }
  ($('displayNameInput') as HTMLInputElement).value = String(map.displayName ?? '');
  ($('resizeW') as HTMLInputElement).value = String(map.width);
  ($('resizeH') as HTMLInputElement).value = String(map.height);
}

function populateMapSelect(maps: MapListEntry[]): void {
  const select = $('mapSelect') as HTMLSelectElement;
  select.innerHTML = '';
  for (const m of maps) {
    const opt = document.createElement('option');
    opt.value = m.file;
    const info = infoByFile.get(m.file);
    const labelName = info?.title || m.displayName;
    const extra = [info?.name, labelName].filter((s) => s && s.length > 0).join(' · ');
    opt.textContent = `${m.file}${extra ? ` (${extra})` : ''} — ${m.width}×${m.height}`;
    select.appendChild(opt);
  }
}

// ── 툴바 & 새 맵 모달 이벤트 배선 ────────────────────────────────────

$('saveBtn').onclick = () => void doSave();
$('undoBtn').onclick = () => applyHistory('undo');
$('redoBtn').onclick = () => applyHistory('redo');
document.querySelectorAll<HTMLButtonElement>('.toolBtn').forEach((b) => {
  b.onclick = () => {
    state.tool = b.dataset.tool as Tool;
    refreshToolbar();
  };
});
$('zoomInBtn').onclick = () => setZoom(nextZoom(state.zoom));
$('zoomOutBtn').onclick = () => setZoom(prevZoom(state.zoom));

const bindChk = (id: string, get: () => boolean, set: (v: boolean) => void): void => {
  const el = $(id) as HTMLInputElement;
  el.checked = get();
  el.onchange = () => {
    set(el.checked);
    refreshToolbar();
    renderer.requestRender();
    updateHint();
  };
};
bindChk('gridChk', () => state.showGrid, (v) => (state.showGrid = v));
bindChk('passChk', () => state.showPassability, (v) => (state.showPassability = v));
bindChk('nightChk', () => state.night, (v) => (state.night = v));
bindChk('moonChk', () => state.moonlight, (v) => (state.moonlight = v));
bindChk('lightChk', () => state.lightPreview, (v) => (state.lightPreview = v));

const sightInput = $('sightRange') as HTMLInputElement;
sightInput.oninput = () => {
  state.sightRange = Number(sightInput.value);
  $('sightLabel').textContent = sightInput.value;
  renderer.requestRender();
};

($('displayNameInput') as HTMLInputElement).onchange = (e) => {
  const map = state.map;
  if (!map) return;
  map.displayName = (e.target as HTMLInputElement).value;
  state.dirty = true;
  refreshToolbar();
};

$('resizeBtn').onclick = () => {
  const map = state.map;
  if (!map) return;
  const w = Number(($('resizeW') as HTMLInputElement).value);
  const h = Number(($('resizeH') as HTMLInputElement).value);
  if (!Number.isInteger(w) || !Number.isInteger(h) || w < 1 || h < 1 || w > 256 || h > 256) {
    alert('크기는 1~256 사이 정수여야 합니다.');
    return;
  }
  if (w === map.width && h === map.height) return;
  if (
    !confirm(
      `맵 크기를 ${map.width}×${map.height} → ${w}×${h} 로 변경할까요?\n(잘리는 영역의 타일/이벤트 위치는 되돌리기 전까지만 복구 가능)`,
    )
  ) {
    return;
  }
  mutateWithSnapshot(() => resizeMap(map, w, h));
  refreshMapInfo();
};

($('mapSelect') as HTMLSelectElement).onchange = (e) => {
  const select = e.target as HTMLSelectElement;
  loadMapFile(select.value).catch((err) => {
    alert(`맵을 열지 못했습니다: ${err}`);
    select.value = state.fileName;
  });
};

// 새 맵 모달
const newMapDialog = $('newMapDialog') as HTMLDialogElement;
const nmTypeSelect = $('nmType') as HTMLSelectElement;
nmTypeSelect.onchange = () => {
  ($('nmDefaultTile') as HTMLInputElement).value = String(
    defaultTileForType(nmTypeSelect.value as LoreMapType),
  );
};

$('newMapBtn').onclick = () => {
  if (state.dirty && !confirm('저장하지 않은 변경이 있습니다. 새 맵을 만들면 현재 미저장 편집이 버려집니다. 계속할까요?')) {
    return;
  }
  newMapDialog.showModal();
};

$('nmCancelBtn').onclick = () => newMapDialog.close();

($('newMapForm') as HTMLFormElement).onsubmit = (e) => {
  e.preventDefault();
  void (async () => {
    const episode = Number(($('nmEpisode') as HTMLSelectElement).value);
    const key = ($('nmKey') as HTMLInputElement).value.trim();
    const title = ($('nmTitle') as HTMLInputElement).value.trim();
    const type = nmTypeSelect.value as LoreMapType;
    const width = Number(($('nmWidth') as HTMLInputElement).value);
    const height = Number(($('nmHeight') as HTMLInputElement).value);
    const defaultTile = Number(($('nmDefaultTile') as HTMLInputElement).value);
    const createCm2 = ($('nmCreateCm2') as HTMLInputElement).checked;

    try {
      const created = await createNewMap({
        episode,
        key,
        type,
        title,
        width,
        height,
        defaultTile,
        createCm2,
      });
      newMapDialog.close();
      state.dirty = false;
      const listRes = await fetchMapList();
      state.tileTable = listRes.tileTable;
      infoByFile = resolveMapInfosByFile(listRes.mapInfos);
      populateMapSelect(listRes.maps);
      ($('mapSelect') as HTMLSelectElement).value = created.file;
      await loadMapFile(created.file);
      flashStatus(
        `새 맵 생성됨: ${created.file}${created.registered ? ` (${created.registered.name})` : ''}`,
      );
    } catch (err) {
      alert(`새 맵 생성 실패:\n${err instanceof Error ? err.message : String(err)}`);
    }
  })();
};

window.addEventListener('beforeunload', (e) => {
  if (state.dirty) e.preventDefault();
});

window.addEventListener('resize', () => renderer.resizeToContainer());

// ── 부트스트랩 ──────────────────────────────────────────────────────

async function boot(): Promise<void> {
  try {
    await tilesets.load();
    const res = await fetchMapList();
    state.tileTable = res.tileTable;
    infoByFile = resolveMapInfosByFile(res.mapInfos);
    populateMapSelect(res.maps);
    renderer.resizeToContainer();

    const params = new URLSearchParams(location.search);
    if (params.get('night') === '1') {
      state.night = true;
      ($('nightChk') as HTMLInputElement).checked = true;
    }
    if (params.get('light') === '1') {
      state.lightPreview = true;
      ($('lightChk') as HTMLInputElement).checked = true;
    }

    let remembered: string | null = null;
    try {
      remembered = localStorage.getItem('lore.lastMap');
    } catch {
      // 무시
    }
    const resolveWanted = (q: string | null): string | null => {
      if (!q) return null;
      if (res.maps.some((m) => m.file === q)) return q;
      for (const [f, info] of infoByFile.entries()) {
        if (info.name.toLowerCase() === q.replace(/\.json$/, '').toLowerCase()) return f;
      }
      return null;
    };
    const wanted = resolveWanted(params.get('map'));
    const initial =
      wanted ?? (remembered && res.maps.some((m) => m.file === remembered) ? remembered : res.maps[0]?.file);
    if (initial) {
      ($('mapSelect') as HTMLSelectElement).value = initial;
      await loadMapFile(initial);
    } else {
      alert(`편집할 맵이 없습니다: ${res.assetsDir}/maps`);
    }
  } catch (e) {
    alert(`초기화 실패: ${e}`);
  }
}

void boot();
