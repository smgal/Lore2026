import { LAYER_META, LORE_TILE_LAYER, getTile, type PaletteKind } from './mvmap';
import {
  A5_BASE,
  A5_COLS,
  A5_PAGE,
  ACTION_COLORS,
  B_COUNT,
  B_SHADOW_BASE,
  REGION_PRESETS,
  SRC_TILE,
  Tilesets,
} from './tilesets';
import type { EditorState } from './state';

/**
 * 활성 레이어에 따라 달라지는 스프라이트 팔레트 패널.
 *  - 원작 타일(-1): 현재 맵의 tiletable.json (0~55) 통합 스탬프 (L0+L1+L2+L3+L5 동시 적용)
 *  - 지면(L0): Lore_A5.png 전체 다중 페이지 (384타일, 128칸 페이지 점프 제공)
 *  - 바닥 장식/오브젝트(L1/L2/L3): Lore_B.png 256타일 (0 = 지우기)
 *  - 빛/그림자(L4): 사분면 비트 0~15
 *  - 행동 오버라이드(L5 region): Lore2026 표준 행동 칩(0~9) + 숫자 입력
 */
export class PalettePanel {
  constructor(
    private root: HTMLElement,
    private title: HTMLElement,
    private state: EditorState,
    private tilesets: Tilesets,
    private onPicked: () => void,
  ) {}

  currentKind(): PaletteKind | null {
    if (this.state.isEventMode) return null;
    if (this.state.activeLayer === LORE_TILE_LAYER) return 'loreTile';
    return LAYER_META[this.state.activeLayer]?.palette ?? null;
  }

  /** 레이어 전환/선택 변경 시 호출. DOM 을 전부 다시 만든다. */
  refresh(): void {
    const kind = this.currentKind();
    this.root.innerHTML = '';
    if (kind === null) {
      this.title.textContent = '팔레트';
      this.root.innerHTML =
        '<div class="palInfo">이벤트 모드 — 캔버스에서 이벤트를 클릭해 선택하고,<br>선택 상태에서 빈 타일을 클릭하면 이동합니다.<br>(Lore2026 맵은 보통 L5 region + .cm2 대본으로 사건을 처리합니다.)</div>';
      return;
    }
    if (kind === 'loreTile') {
      this.title.textContent = '팔레트 — 원작 타일 (0~55 통합)';
      this.buildLoreTile();
      return;
    }
    this.title.textContent = `팔레트 — ${LAYER_META[this.state.activeLayer].label}`;
    if (kind === 'a5') this.buildA5();
    else if (kind === 'b') this.buildB();
    else if (kind === 'shadow') this.buildShadow();
    else this.buildRegion();
  }

  private buildLoreTile(): void {
    const items = this.state.currentLorePalette();
    if (items.length === 0) {
      this.root.innerHTML =
        '<div class="palInfo">이 맵은 tiletable.json 매핑이 없습니다. L0~L5 개별 레이어로 편집하세요.</div>';
      return;
    }

    const cols = 8;
    const rows = Math.ceil(items.length / cols);
    const cell = 42;
    const canvas = document.createElement('canvas');
    canvas.width = cols * cell;
    canvas.height = rows * cell;
    canvas.style.width = '100%';
    const ctx = canvas.getContext('2d')!;
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = '#101218';
    ctx.fillRect(0, 0, canvas.width, canvas.height);

    items.forEach((entry, idx) => {
      const col = idx % cols;
      const row = Math.floor(idx / cols);
      const x = col * cell;
      const y = row * cell;

      const gr = this.tilesets.a5Rect(entry.a5);
      if (gr) ctx.drawImage(this.tilesets.a5, gr.sx, gr.sy, gr.sw, gr.sh, x, y, cell, cell);
      for (const bid of [entry.decor, entry.obj0, entry.obj1]) {
        if (bid > 0) {
          const br = this.tilesets.bRect(bid);
          if (br) ctx.drawImage(this.tilesets.b, br.sx, br.sy, br.sw, br.sh, x, y, cell, cell);
        }
      }

      // 하단 액션 색상 띠
      const barColor = ACTION_COLORS[entry.actionCode];
      if (barColor) {
        ctx.fillStyle = barColor;
        ctx.fillRect(x, y + cell - 5, cell, 5);
      }

      // 좌상단 타일 번호 라벨
      const badge = entry.isDefault ? `${entry.tile}★` : String(entry.tile);
      ctx.fillStyle = 'rgba(0, 0, 0, 0.72)';
      ctx.fillRect(x, y, Math.min(cell, badge.length * 7 + 5), 14);
      ctx.fillStyle = entry.isDefault ? '#ffd860' : entry.isHiddenEvent ? '#70ff70' : '#ffffff';
      ctx.font = 'bold 10px monospace';
      ctx.textBaseline = 'top';
      ctx.fillText(badge, x + 2, y + 2);

      if (entry.tile === this.state.selLoreTile) {
        this.drawSel(ctx, col, row, cell);
      }
    });

    canvas.addEventListener('pointerdown', (e) => {
      const { col, row } = this.cellAt(canvas, e, cell);
      const idx = row * cols + col;
      if (idx >= 0 && idx < items.length) {
        this.state.selLoreTile = items[idx].tile;
        this.refresh();
        this.onPicked();
      }
    });
    this.root.appendChild(canvas);

    const cur = items.find((e) => e.tile === this.state.selLoreTile);
    const info = document.createElement('div');
    info.className = 'palInfo';
    if (cur) {
      info.innerHTML =
        `선택: <b>타일 #${cur.tile}</b> (${cur.actionName} — ${cur.labelKo})<br>` +
        `구성: A5#${cur.a5} · L1:${cur.decor} · L2:${cur.obj0} · L3:${cur.obj1} · region:${cur.region}<br>` +
        `우클릭 지우기는 맵 기본 바닥으로 되돌립니다.`;
    }
    this.root.appendChild(info);
  }

  private buildA5(): void {
    const a5Count = this.tilesets.a5Count;
    const totalPages = Math.ceil(a5Count / A5_PAGE);
    const totalRows = Math.ceil(a5Count / A5_COLS);
    const cell = 42;

    if (totalPages > 1) {
      const chips = document.createElement('div');
      chips.className = 'chipRow';
      chips.style.marginBottom = '6px';
      const curPage = Math.floor(this.state.selA5 / A5_PAGE);
      for (let p = 0; p < totalPages; p++) {
        const lo = p * A5_PAGE;
        const hi = Math.min(a5Count - 1, (p + 1) * A5_PAGE - 1);
        const chip = document.createElement('span');
        chip.className = 'chip' + (p === curPage ? ' sel' : '');
        chip.textContent = `${p + 1}쪽 (${lo}~${hi})`;
        chip.onclick = () => {
          const scroller = this.root.querySelector('.palScroll') as HTMLElement | null;
          if (scroller) {
            const pageTopRatio = (p * (A5_PAGE / A5_COLS)) / totalRows;
            scroller.scrollTop = pageTopRatio * scroller.scrollHeight;
          }
        };
        chips.appendChild(chip);
      }
      this.root.appendChild(chips);
    }

    const wrap = document.createElement('div');
    wrap.className = 'palScroll';

    const canvas = document.createElement('canvas');
    canvas.width = A5_COLS * cell;
    canvas.height = totalRows * cell;
    canvas.style.width = '100%';
    const ctx = canvas.getContext('2d')!;
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = '#000';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    // 실제 시트 비율 그대로 렌더링 (찌그러짐 방지)
    const srcW = A5_COLS * SRC_TILE;
    const srcH = totalRows * SRC_TILE;
    ctx.drawImage(this.tilesets.a5, 0, 0, srcW, srcH, 0, 0, canvas.width, canvas.height);

    // 페이지 경계선 표시
    for (let p = 1; p < totalPages; p++) {
      const y = p * (A5_PAGE / A5_COLS) * cell;
      ctx.strokeStyle = '#ffd040';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(0, y + 0.5);
      ctx.lineTo(canvas.width, y + 0.5);
      ctx.stroke();
    }

    this.drawSel(ctx, this.state.selA5 % A5_COLS, Math.floor(this.state.selA5 / A5_COLS), cell);

    canvas.addEventListener('pointerdown', (e) => {
      const { col, row } = this.cellAt(canvas, e, cell);
      const idx = row * A5_COLS + col;
      if (idx >= 0 && idx < a5Count) {
        const prevScroll = wrap.scrollTop;
        this.state.selA5 = idx;
        this.refresh();
        const nextWrap = this.root.querySelector('.palScroll') as HTMLElement | null;
        if (nextWrap) nextWrap.scrollTop = prevScroll;
        this.onPicked();
      }
    });
    wrap.appendChild(canvas);
    this.root.appendChild(wrap);

    const info = document.createElement('div');
    info.className = 'palInfo';
    info.textContent = `선택: A5 #${this.state.selA5} (${Math.floor(this.state.selA5 / A5_PAGE) + 1}쪽) → 데이터값 ${A5_BASE + this.state.selA5}`;
    this.root.appendChild(info);
  }

  private buildB(): void {
    const cell = 21;
    const cols = 16;
    const canvas = document.createElement('canvas');
    canvas.width = cols * cell;
    canvas.height = cols * cell;
    canvas.style.width = '100%';
    const ctx = canvas.getContext('2d')!;
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = '#101218';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(this.tilesets.b, 0, 0, canvas.width, canvas.height);
    const sel = this.state.selB;
    if (sel > 0) {
      const { col, row } = bIdToCell(sel);
      this.drawSel(ctx, col, row, cell);
    }

    canvas.addEventListener('pointerdown', (e) => {
      const { col, row } = this.cellAt(canvas, e, cell);
      const id = col < 8 ? row * 8 + col : 128 + row * 8 + (col - 8);
      if (id >= 0 && id < B_COUNT) {
        this.state.selB = id;
        this.refresh();
        this.onPicked();
      }
    });
    this.root.appendChild(canvas);

    const info = document.createElement('div');
    info.className = 'palInfo';
    info.textContent =
      this.state.selB === 0
        ? '선택: 없음(0) — 지우기'
        : `선택: B #${this.state.selB}${this.state.selB >= 240 ? ' (⚠ 야간 그림자 예약 스프라이트)' : ''}`;
    this.root.appendChild(info);

    const chips = document.createElement('div');
    chips.className = 'chipRow';
    const erase = document.createElement('span');
    erase.className = 'chip' + (this.state.selB === 0 ? ' sel' : '');
    erase.textContent = '지우기 (0)';
    erase.onclick = () => {
      this.state.selB = 0;
      this.refresh();
      this.onPicked();
    };
    chips.appendChild(erase);
    this.root.appendChild(chips);
  }

  private buildShadow(): void {
    const cell = 42;
    const cols = 8;
    const canvas = document.createElement('canvas');
    canvas.width = cols * cell;
    canvas.height = 2 * cell;
    canvas.style.width = '100%';
    const ctx = canvas.getContext('2d')!;
    ctx.imageSmoothingEnabled = false;
    for (let i = 0; i < 16; i++) {
      const col = i % cols;
      const row = Math.floor(i / cols);
      const x = col * cell;
      const y = row * cell;
      ctx.fillStyle = '#c8b070';
      ctx.fillRect(x, y, cell, cell);
      if (i > 0) {
        const r = this.tilesets.bRect(B_SHADOW_BASE + i);
        if (r) ctx.drawImage(this.tilesets.b, r.sx, r.sy, SRC_TILE, SRC_TILE, x, y, cell, cell);
      }
      ctx.fillStyle = i === 0 ? '#14161c' : '#fff';
      ctx.font = '11px monospace';
      ctx.textBaseline = 'top';
      ctx.fillText(String(i), x + 3, y + 3);
      ctx.strokeStyle = '#3a4054';
      ctx.strokeRect(x + 0.5, y + 0.5, cell - 1, cell - 1);
    }
    const sel = this.state.selShadow;
    this.drawSel(ctx, sel % cols, Math.floor(sel / cols), cell);

    canvas.addEventListener('pointerdown', (e) => {
      const { col, row } = this.cellAt(canvas, e, cell);
      const v = row * cols + col;
      if (v >= 0 && v <= 15) {
        this.state.selShadow = v;
        this.refresh();
        this.onPicked();
      }
    });
    this.root.appendChild(canvas);

    const info = document.createElement('div');
    info.className = 'palInfo';
    info.innerHTML =
      `선택: ${sel} — ` +
      (sel === 0 ? '항상 밝음 (광원 지역)' : sel === 15 ? '야간 완전 암전' : '부분 그림자 (사분면)') +
      '<br>비트: 1=좌상 2=우상 4=좌하 8=우하';
    this.root.appendChild(info);
  }

  private buildRegion(): void {
    const presetWrap = document.createElement('div');
    presetWrap.className = 'chipRow';
    for (const p of REGION_PRESETS) {
      const chip = document.createElement('span');
      chip.className = 'chip' + (p.region === this.state.selRegion ? ' sel' : '');
      chip.textContent = `${p.region}: ${p.name}`;
      chip.title = p.labelKo;
      chip.style.borderColor = p.color;
      chip.onclick = () => {
        this.state.selRegion = p.region;
        this.refresh();
        this.onPicked();
      };
      presetWrap.appendChild(chip);
    }
    this.root.appendChild(presetWrap);

    const curPreset = REGION_PRESETS.find((p) => p.region === this.state.selRegion);
    const desc = document.createElement('div');
    desc.className = 'palInfo';
    desc.textContent = curPreset
      ? `선택: ${curPreset.region} (${curPreset.name}) — ${curPreset.labelKo}`
      : `선택: ${this.state.selRegion} (Lore2026 행동 범위 0~9 밖)`;
    this.root.appendChild(desc);

    const row = document.createElement('div');
    row.className = 'row';
    row.style.marginTop = '8px';
    row.innerHTML = `직접 입력 <input type="number" min="0" max="255" class="num" value="${this.state.selRegion}" />`;
    const input = row.querySelector('input')!;
    input.addEventListener('change', () => {
      const v = Math.max(0, Math.min(255, Number(input.value) || 0));
      this.state.selRegion = v;
      this.refresh();
      this.onPicked();
    });
    this.root.appendChild(row);

    // 현재 맵에서 사용 중인 지역 값
    const map = this.state.map;
    if (map) {
      const used = new Set<number>();
      for (let y = 0; y < map.height; y++) {
        for (let x = 0; x < map.width; x++) {
          const v = getTile(map, 5, x, y);
          if (v > 0) used.add(v);
        }
      }
      if (used.size > 0) {
        const label = document.createElement('div');
        label.className = 'palInfo';
        label.textContent =
          '이 맵에서 사용 중: ' +
          [...used]
            .sort((a, b) => a - b)
            .map((v) => {
              const p = REGION_PRESETS.find((r) => r.region === v);
              return p ? `${v}(${p.name})` : String(v);
            })
            .join(', ');
        this.root.appendChild(label);
      }
    }
  }

  private cellAt(
    canvas: HTMLCanvasElement,
    e: PointerEvent,
    cell: number,
  ): { col: number; row: number } {
    const rect = canvas.getBoundingClientRect();
    const scale = canvas.width / rect.width;
    const col = Math.floor(((e.clientX - rect.left) * scale) / cell);
    const row = Math.floor(((e.clientY - rect.top) * scale) / cell);
    return { col, row };
  }

  private drawSel(ctx: CanvasRenderingContext2D, col: number, row: number, cell: number): void {
    ctx.strokeStyle = '#ffffff';
    ctx.lineWidth = 2;
    ctx.strokeRect(col * cell + 1, row * cell + 1, cell - 2, cell - 2);
    ctx.strokeStyle = '#3563c4';
    ctx.strokeRect(col * cell + 3, row * cell + 3, cell - 6, cell - 6);
  }
}

function bIdToCell(id: number): { col: number; row: number } {
  if (id < 128) return { col: id % 8, row: Math.floor(id / 8) };
  const localId = id - 128;
  return { col: 8 + (localId % 8), row: Math.floor(localId / 8) };
}
