#!/usr/bin/env node
// Lore2026 맵 에디터 MCP 서버 — dev 서버의 /api/ai/* 를 MCP 도구 18종으로 노출한다.
// 사용 전 에디터 dev 서버가 떠 있어야 한다: cd tools/mapEditor && pnpm dev
// 대상 URL 은 LORE_EDITOR_URL(또는 HADAR_EDITOR_URL) 환경변수 (기본 http://localhost:5310).
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import { z } from 'zod';

const BASE = process.env.LORE_EDITOR_URL ?? process.env.HADAR_EDITOR_URL ?? 'http://localhost:5310';

async function api(method, path, body) {
  let res;
  try {
    res = await fetch(BASE + path, {
      method,
      headers: body !== undefined ? { 'Content-Type': 'application/json' } : undefined,
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
  } catch (e) {
    throw new Error(
      `에디터 서버(${BASE})에 연결 실패: ${e.message}. ` +
        'tools/mapEditor 에서 `pnpm dev` 로 서버를 먼저 띄우세요.',
    );
  }
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path} → ${res.status}: ${text}`);
  return text;
}

async function apiPng(path) {
  let res;
  try {
    res = await fetch(BASE + path);
  } catch (e) {
    throw new Error(
      `에디터 서버(${BASE})에 연결 실패: ${e.message}. ` +
        'tools/mapEditor 에서 `pnpm dev` 로 서버를 먼저 띄우세요.',
    );
  }
  if (!res.ok) throw new Error(`GET ${path} → ${res.status}: ${await res.text()}`);
  return Buffer.from(await res.arrayBuffer()).toString('base64');
}

const server = new McpServer({ name: 'lore-map-editor', version: '0.2.0' });

function tool(name, description, shape, fn) {
  server.registerTool(name, { description, inputSchema: shape }, async (args) => {
    try {
      const text = await fn(args);
      return { content: [{ type: 'text', text }] };
    } catch (e) {
      return { content: [{ type: 'text', text: String(e.message ?? e) }], isError: true };
    }
  });
}

const fileArg = z
  .string()
  .describe('맵 파일명("Map005.json") 또는 논리 맵 이름("E1_Lava", "E1_CastleLore" 등) 모두 사용 가능');

const regionArgs = {
  x: z.number().int().optional().describe('영역 시작 x (0-based, 기본 0)'),
  y: z.number().int().optional().describe('영역 시작 y (0-based, 기본 0)'),
  w: z.number().int().optional().describe('영역 너비 (기본 맵 전체)'),
  h: z.number().int().optional().describe('영역 높이 (기본 맵 전체)'),
};

function regionQuery(args) {
  const q = new URLSearchParams();
  for (const k of ['x', 'y', 'w', 'h']) if (args[k] !== undefined) q.set(k, String(args[k]));
  return q;
}

tool(
  'get_guide',
  'Lore2026 맵 구조·원작 타일(0~55) 빠른 편집 레시피·좌표계(API=0-based, CM2=1-based)·API 전체 가이드(markdown). 편집 전 먼저 한 번 읽을 것.',
  {},
  () => api('GET', '/api/ai/guide'),
);

tool(
  'current_map',
  '브라우저 에디터가 지금 열고 있는 맵 파일 조회. 사용자가 "지금 맵"이라고 하면 먼저 호출할 것.',
  {},
  () => api('GET', '/api/ai/current'),
);

tool(
  'list_maps',
  '편집 가능한 맵 목록 (파일명, 논리 이름 E1_..., 편/유형/기본타일, 크기). episode 또는 q 로 필터 가능.',
  {
    episode: z.number().int().min(1).max(3).optional().describe('편 필터 (1, 2, 3)'),
    q: z.string().optional().describe('파일명·논리 이름·한글 제목 검색어'),
  },
  (args) => {
    const q = new URLSearchParams();
    if (args.episode !== undefined) q.set('episode', String(args.episode));
    if (args.q) q.set('q', args.q);
    const qs = q.toString();
    return api('GET', `/api/ai/maps${qs ? `?${qs}` : ''}`);
  },
);

tool(
  'create_map',
  '새 Lore2026 맵 생성 및 MapInfos.json + tiletable.json + 빈 .cm2 대본 자동 등록. file 을 생략하면 Map{다음번호}.json 이 자동 배정된다.',
  {
    width: z.number().int().min(1).max(256).describe('맵 가로 칸 수 (1~256)'),
    height: z.number().int().min(1).max(256).describe('맵 세로 칸 수 (1~256)'),
    episode: z.number().int().min(1).max(3).optional().describe('편 번호 (1, 2, 3 · 기본 1)'),
    key: z.string().optional().describe('영문 맵 키, 예: "SecretCave" → E1_SecretCave 로 등록'),
    registerAs: z.string().optional().describe('논리 이름 직접 지정, 예: "E1_SecretCave"'),
    type: z.enum(['town', 'keep', 'ground', 'den']).optional().describe('맵 유형 (기본 "den")'),
    title: z.string().optional().describe('한국어 맵 제목, 예: "비밀 동굴"'),
    displayName: z.string().optional().describe('표시 이름 (생략 시 title 사용)'),
    defaultTile: z.number().int().min(0).max(55).optional().describe('기본 바닥 원작 타일 번호 (생략 시 유형별 기본값)'),
    file: z.string().optional().describe('파일명 직접 지정 (생략 권장 — 자동 MapNNN.json 배정)'),
    groundA5: z.number().int().min(0).optional().describe('원작 타일 대신 특정 A5 인덱스로 전체 채울 때만 지정'),
    shadow: z.number().int().min(0).max(15).optional().describe('초기 그림자 값 (기본: den=15, 그 외=0)'),
    createCm2: z.boolean().optional().describe('빈 .cm2 대본 파일도 함께 생성할지 여부 (기본 true)'),
  },
  (args) => api('POST', '/api/ai/maps', args),
);

tool(
  'map_summary',
  '맵 요약 조회: 크기, Lore 메타데이터(E1_... 이름, 편, 유형, 기본 타일, cm2 경로), 이 맵의 원작 타일 팔레트(tile 0~55 별 액션·설명·사용 횟수), 레이어 히스토그램.',
  { file: fileArg },
  (args) => api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}`),
);

tool(
  'read_region',
  '특정 영역의 타일 값을 2D 배열로 읽기(최대 20000칸). ★ 권장: layer="tile" 로 읽으면 5개 레이어가 합쳐진 원작 타일 번호(0~55) 2D 배열과 legend 가 한 번에 반환된다.',
  {
    file: fileArg,
    layer: z
      .string()
      .describe('★ 권장: "tile" (원작 0~55 통합) | 개별 레이어: ground | decor | objLower | objUpper | shadow | region'),
    ...regionArgs,
    as: z
      .enum(['a5', 'action'])
      .optional()
      .describe('layer="ground" 일 때 "a5"(0~383 인덱스), layer="region" 일 때 "action"(액션 문자열)으로 변환'),
    as_a5: z.boolean().optional().describe('(하위 호환) true 면 ground 값을 A5 인덱스로 변환'),
  },
  (args) => {
    const q = regionQuery(args);
    q.set('layer', args.layer);
    if (args.as) q.set('as', args.as);
    else if (args.as_a5) q.set('as', 'a5');
    return api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}/region?${q}`);
  },
);

tool(
  'edit_map',
  '배치 편집 — 여러 op 를 한 호출에 모아 한 번 저장한다.\n' +
    '★ 가장 쉬운 방법: layer:"tile" 과 tile:(0~55) 를 쓰면 바닥(L0)·장식(L1)·오브젝트(L2,L3)·행동(L5) 5개 레이어가 한 번에 정확히 기록된다.\n' +
    'op 종류:\n' +
    '- set / rect / fill / setCells: layer="tile"(값 tile:0~55) 또는 ground(a5:0~383) / decor·objLower·objUpper(b:0~255) / shadow(value:0~15) / region(action:"EVENT"|"TALK"|"SIGN"|"ENTER"|"BLOCK"|"MOVE"|"WATER"|"SWAMP"|"LAVA"|"AUTO" 또는 value:0~9)\n' +
    '- setAction: {op:"setAction", x, y, w?, h?, action:"EVENT"|...} — 그림에 맞춰 L5 행동 오버라이드를 자동 설정\n' +
    '- clearCell: {op:"clearCell", x, y, w?, h?} — 맵의 기본 바닥으로 초기화(잔여 오브젝트·region 모두 제거)\n' +
    '- resize: {op:"resize", width, height}\n' +
    '- setDisplayName: {op:"setDisplayName", displayName}',
  {
    file: fileArg,
    ops: z
      .array(z.record(z.any()))
      .describe(
        '예: [{"op":"rect","layer":"tile","x":10,"y":10,"w":5,"h":5,"tile":44},{"op":"set","layer":"tile","x":12,"y":12,"tile":23}]',
      ),
  },
  (args) => api('POST', `/api/ai/maps/${encodeURIComponent(args.file)}/edit`, { ops: args.ops }),
);

tool(
  'passability',
  '영역의 최종 통행/액션 판정(MOVE/BLOCK/WATER/SWAMP/LAVA/CLIFF/ENTER/SIGN/TALK/EVENT) 2D 배열 조회. 길 막힘 검증용.',
  { file: fileArg, ...regionArgs },
  (args) =>
    api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}/passability?${regionQuery(args)}`),
);

tool(
  'validate_map',
  '맵 무결성 검사 (레이어 값 범위, Lore_A5 동적 범위, region 0~9, cm2 파일 유무, 이벤트 규약). 편집 후 호출 권장.',
  { file: fileArg },
  (args) => api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}/validate`),
);

tool(
  'get_palette',
  '전체 타일 카탈로그 JSON 조회. file 을 지정하면 해당 맵의 원작 타일(0~55) 팔레트도 함께 반환한다.',
  {
    file: z.string().optional().describe('선택: 특정 맵 파일명 또는 논리 이름(예: "E1_CastleLore")'),
  },
  (args) => {
    const q = args.file ? `?file=${encodeURIComponent(args.file)}` : '';
    return api('GET', `/api/ai/palette${q}`);
  },
);

tool('list_events', '맵의 정적 JSON 이벤트 목록 조회 (Lore2026 기본 맵은 보통 비어 있고 L5 region + cm2 를 사용).', { file: fileArg }, (args) =>
  api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}/events`),
);

tool(
  'get_event',
  '단일 정적 JSON 이벤트 조회.',
  { file: fileArg, id: z.number().int().min(1) },
  (args) => api('GET', `/api/ai/maps/${encodeURIComponent(args.file)}/events/${args.id}`),
);

const eventFields = {
  x: z.number().int().optional(),
  y: z.number().int().optional(),
  note: z.string().optional().describe('편집용 메모'),
  dialogLines: z.array(z.string()).optional().describe('대사 줄 (code 401)'),
  hadarEvent: z
    .union([z.null(), z.object({ kind: z.string(), payload: z.record(z.any()).optional() })])
    .optional()
    .describe('확장 이벤트: {"kind":"warp","payload":{"map":"E1_CastleLore","x":10,"y":20}} 등. null 이면 제거'),
};

tool(
  'create_event',
  '정적 JSON 이벤트 생성. type 만 주면 TALK001 식 자동 명명.',
  {
    file: fileArg,
    type: z.enum(['TALK', 'SIGN', 'EVENT', 'ENTER', 'NPC']).optional(),
    name: z.string().optional().describe('직접 명명 시 (type 대신)'),
    ...eventFields,
  },
  (args) => {
    const { file, ...body } = args;
    return api('POST', `/api/ai/maps/${encodeURIComponent(file)}/events`, body);
  },
);

tool(
  'update_event',
  '정적 JSON 이벤트 부분 수정.',
  { file: fileArg, id: z.number().int().min(1), name: z.string().optional(), ...eventFields },
  (args) => {
    const { file, id, ...body } = args;
    return api('PATCH', `/api/ai/maps/${encodeURIComponent(file)}/events/${id}`, body);
  },
);

tool('delete_event', '정적 JSON 이벤트 삭제.', { file: fileArg, id: z.number().int().min(1) }, (args) =>
  api('DELETE', `/api/ai/maps/${encodeURIComponent(args.file)}/events/${args.id}`),
);

server.registerTool(
  'preview',
  {
    description:
      '맵을 게임과 동일하게 PNG 로 렌더링해 반환. 기본적으로 좌표 눈금자(coords=true)와 격자(grid=true)를 함께 그려 좌표 오독을 방지한다. ' +
      '상호작용 칸은 색 테두리(마젠타=TALK, 시안=SIGN, 초록=EVENT, 노랑=ENTER)로 강조된다.',
    inputSchema: {
      file: fileArg,
      ...regionArgs,
      tile: z.number().int().min(2).max(48).optional().describe('타일당 픽셀 (기본 16, 좁은 영역 정밀 확인 시 24 권장)'),
      night: z.boolean().optional().describe('야간 뷰'),
      moonlight: z.boolean().optional().describe('달빛 여부 (미지정 시 맵 유형 기본값)'),
      playerX: z.number().int().optional().describe('광원(플레이어) 위치 x'),
      playerY: z.number().int().optional().describe('광원(플레이어) 위치 y'),
      sight: z.number().int().min(1).max(5).optional().describe('시야 반경 (기본 2)'),
      events: z.boolean().optional().describe('상호작용/이벤트 테두리 표시 (기본 true)'),
      grid: z.boolean().optional().describe('격자선 표시 (기본 true)'),
      coords: z.boolean().optional().describe('상단·좌측 좌표 눈금자 표시 (기본 true)'),
    },
  },
  async (args) => {
    try {
      const q = regionQuery(args);
      if (args.tile !== undefined) q.set('tile', String(args.tile));
      if (args.night) q.set('night', '1');
      if (args.moonlight !== undefined) q.set('moonlight', args.moonlight ? '1' : '0');
      if (args.playerX !== undefined) q.set('playerX', String(args.playerX));
      if (args.playerY !== undefined) q.set('playerY', String(args.playerY));
      if (args.sight !== undefined) q.set('sight', String(args.sight));
      if (args.events === false) q.set('events', '0');
      if (args.grid !== false) q.set('grid', '1');
      if (args.coords !== false) q.set('coords', '1');
      const data = await apiPng(`/api/ai/maps/${encodeURIComponent(args.file)}/preview.png?${q}`);
      return { content: [{ type: 'image', data, mimeType: 'image/png' }] };
    } catch (e) {
      return { content: [{ type: 'text', text: String(e.message ?? e) }], isError: true };
    }
  },
);

server.registerTool(
  'palette_sheet',
  {
    description:
      '번호가 찍힌 타일 팔레트 시트 PNG 한 장 반환. 개별 타일을 수십 번 조회하지 말고 이 도구 한 번으로 생김새와 번호를 확인할 것.\n' +
      '- kind="tile" (file 필수): 해당 맵의 원작 타일(0~55) 전체 번호표 + 하단 액션 색상 띠(★ 표시=기본 바닥)\n' +
      '- kind="a5" (page 0~2 선택): Lore_A5 지면 시트 번호표\n' +
      '- kind="b": Lore_B 오브젝트 시트(1~255) 번호표',
    inputSchema: {
      kind: z.enum(['tile', 'a5', 'b']).optional().describe('팔레트 종류 (file 지정 시 기본 "tile", 미지정 시 "a5")'),
      file: z.string().optional().describe('kind="tile" 일 때 대상 맵 파일명 또는 논리 이름(예: "E1_CastleLore")'),
      page: z.number().int().min(0).optional().describe('kind="a5" 일 때 특정 페이지(0, 1, 2)만 볼 경우 지정'),
    },
  },
  async (args) => {
    try {
      const q = new URLSearchParams();
      if (args.kind) q.set('kind', args.kind);
      if (args.file) q.set('file', args.file);
      if (args.page !== undefined) q.set('page', String(args.page));
      const data = await apiPng(`/api/ai/palette.png?${q}`);
      return { content: [{ type: 'image', data, mimeType: 'image/png' }] };
    } catch (e) {
      return { content: [{ type: 'text', text: String(e.message ?? e) }], isError: true };
    }
  },
);

server.registerTool(
  'tile_image',
  {
    description: '단일 타일 하나의 48×48 PNG 확인 (여러 타일을 한꺼번에 볼 때는 palette_sheet 권장).',
    inputSchema: {
      a5: z.number().int().min(0).optional().describe('Lore_A5 지면 타일 인덱스 (0~383)'),
      b: z.number().int().min(1).max(255).optional().describe('Lore_B 오브젝트 타일 id (1~255)'),
    },
  },
  async (args) => {
    try {
      const q = args.a5 !== undefined ? `a5=${args.a5}` : args.b !== undefined ? `b=${args.b}` : null;
      if (!q) return { content: [{ type: 'text', text: 'a5 또는 b 인자가 필요합니다.' }], isError: true };
      const data = await apiPng(`/api/ai/tile.png?${q}`);
      return { content: [{ type: 'image', data, mimeType: 'image/png' }] };
    } catch (e) {
      return { content: [{ type: 'text', text: String(e.message ?? e) }], isError: true };
    }
  },
);

const transport = new StdioServerTransport();
await server.connect(transport);
