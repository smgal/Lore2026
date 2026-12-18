import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PNG } from 'pngjs';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js';
import { handleAiApi } from '../server/ai_api.ts';
import { createStore, getA5Count, listMapFiles, readMapFile, readTileTable } from '../server/store.ts';
import { sendError } from '../server/util.ts';
import { eventActionGrid } from '../src/mvmap.ts';
import { decodeLoreTileAt, listMapLoreTiles, type LoreMapType } from '../src/tiletable.ts';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const REAL_ASSETS = path.resolve(ROOT, '../../lore2026_app/assets');
const GUIDE_PATH = path.join(ROOT, 'AI_GUIDE.md');

async function main(): Promise<void> {
  console.log('1) 실제 Lore2026 맵 68개 읽기 전용 정합성 검증...');
  const realStore = createStore(REAL_ASSETS);
  const a5Count = getA5Count(realStore);
  assert.equal(a5Count, 384, `Lore_A5 타일 수가 384여야 함 (실제: ${a5Count})`);

  const { maps } = listMapFiles(realStore);
  assert.equal(maps.length, 68, `맵 개수가 68개여야 함 (실제: ${maps.length})`);

  const table = readTileTable(realStore);
  assert.ok(table, 'tiletable.json 로드 성공');

  const castleAtlasFiles = new Set(['Map006.json', 'Map032.json', 'Map051.json', 'Map052.json']);
  for (const item of maps) {
    assert.ok(item.lore, `${item.file} 의 MapInfos 메타데이터가 있어야 함`);
    const { map, info } = readMapFile(realStore, item.file);
    const fb =
      info && typeof info.episode === 'number'
        ? {
            episode: info.episode,
            type: (info.type ?? 'town') as LoreMapType,
            defaultTile: info.default ?? 0,
          }
        : null;
    const pal = listMapLoreTiles(table, info?.name ?? null, fb);
    assert.ok(pal.length > 0, `${item.file} (${info?.name}) 원작 타일 팔레트가 비어있지 않아야 함`);

    const evGrid = eventActionGrid(map);
    let unknownCells = 0;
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
          pal,
        );
        if (t < 0) unknownCells++;
      }
    }
    // 로어성 4개 맵은 표준 아틀라스 확장 타일(A5#345~349, 카운터/창문) 17칸을 사용한다.
    // 창살(A5#344)은 town[55]에 등록되어 원작 타일 55로 역산된다.
    const expectedUnknown = castleAtlasFiles.has(item.file) ? 17 : 0;
    assert.equal(
      unknownCells,
      expectedUnknown,
      `${item.file} (${info?.name}) 의 확장 아틀라스 칸 수가 예상(${expectedUnknown})과 일치해야 함 (실제: ${unknownCells})`,
    );
  }
  console.log('   ✓ 68개 전체 맵 정합성 확인 (로어성 4개 맵의 표준 아틀라스 개구부 타일 포함)!');

  // 2) 임시 복사본에서 HTTP AI API + PNG 렌더링 + 새 맵 생성 테스트
  console.log('2) 임시 애셋 복사본에서 OpenAPI REST 엔드포인트 통합 검증...');
  const tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'lore-mapeditor-test-'));
  try {
    for (const sub of ['maps', 'images', 'common', 'ep1']) {
      fs.cpSync(path.join(REAL_ASSETS, sub), path.join(tmpRoot, sub), { recursive: true });
    }
    const tmpStore = createStore(tmpRoot);

    const srv = http.createServer((req, res) => {
      void (async () => {
        const url = new URL(req.url ?? '/', 'http://localhost');
        if (await handleAiApi(tmpStore, req, res, url, GUIDE_PATH)) return;
        sendError(res, 404, 'not found');
      })().catch((e) => sendError(res, 500, String(e)));
    });

    await new Promise<void>((resolve) => srv.listen(0, '127.0.0.1', () => resolve()));
    const addr = srv.address();
    assert.ok(addr && typeof addr === 'object');
    const baseUrl = `http://127.0.0.1:${addr.port}`;

    try {
      // 가이드 조회
      const guideRes = await fetch(`${baseUrl}/api/ai`);
      assert.equal(guideRes.status, 200);
      const guideText = await guideRes.text();
      assert.ok(guideText.includes('layer: "tile"'));

      // 논리 이름으로 요약 조회 (E1_Lava -> Map005.json)
      const sumRes = await fetch(`${baseUrl}/api/ai/maps/E1_Lava`);
      assert.equal(sumRes.status, 200);
      const sumJson = (await sumRes.json()) as {
        file: string;
        lore: { name: string; episode: number };
        tilePalette: { tile: number }[];
        customCells: number;
      };
      assert.equal(sumJson.file, 'Map005.json');
      assert.equal(sumJson.lore.name, 'E1_Lava');
      assert.equal(sumJson.customCells, 0);
      assert.ok(sumJson.tilePalette.length > 10);

      // 원작 타일(layer=tile) 읽기 & 배치 편집 라운드트립 (E1_CastleLore)
      const editRes = await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/edit`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          ops: [
            { op: 'rect', layer: 'tile', x: 5, y: 5, w: 3, h: 3, tile: 44 },
            { op: 'set', layer: 'tile', x: 6, y: 6, tile: 23 }, // 푯말
            { op: 'set', layer: 'tile', x: 7, y: 7, tile: 0 }, // 숨은 이벤트
            { op: 'setCells', layer: 'tile', x: 5, y: 5, rows: [[44, -1, 44]] },
          ],
        }),
      });
      assert.equal(editRes.status, 200);
      const editJson = (await editRes.json()) as { ok: boolean; warnings: string[] };
      assert.equal(editJson.ok, true);
      assert.equal(editJson.warnings.length, 0);

      const regRes = await fetch(
        `${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=tile&x=5&y=5&w=3&h=3`,
      );
      assert.equal(regRes.status, 200);
      const regJson = (await regRes.json()) as { rows: number[][]; legend: Record<string, string> };
      assert.equal(regJson.rows[1][1], 23, '(6,6) 칸이 원작 타일 23(푯말)이어야 함');
      assert.equal(regJson.rows[2][2], 0, '(7,7) 칸이 원작 타일 0(숨은 이벤트)이어야 함');
      assert.ok(regJson.legend['23']?.includes('SIGN'));
      assert.ok(regJson.legend['0']?.includes('EVENT'));

      // 통행 판정 검증
      const passRes = await fetch(
        `${baseUrl}/api/ai/maps/E1_CastleLore/passability?x=5&y=5&w=3&h=3`,
      );
      const passJson = (await passRes.json()) as { rows: string[][] };
      assert.equal(passJson.rows[0][0], 'MOVE');
      assert.equal(passJson.rows[1][1], 'SIGN');
      assert.equal(passJson.rows[2][2], 'EVENT');

      // 다중 페이지 A5 타일(>=128) 직접 편집 및 단일 타일 PNG 렌더링 확인
      const hiA5Edit = await fetch(`${baseUrl}/api/ai/maps/E1_Lava/edit`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          ops: [{ op: 'set', layer: 'ground', x: 2, y: 2, a5: 250 }],
        }),
      });
      assert.equal(hiA5Edit.status, 200);

      const tilePngRes = await fetch(`${baseUrl}/api/ai/tile.png?a5=250`);
      assert.equal(tilePngRes.status, 200);
      const tilePng = PNG.sync.read(Buffer.from(await tilePngRes.arrayBuffer()));
      assert.equal(tilePng.width, 48);
      assert.equal(tilePng.height, 48);

      // 좌표 눈금자 포함 preview.png 및 번호표 palette.png 렌더링 확인
      const prevRes = await fetch(
        `${baseUrl}/api/ai/maps/E1_CastleLore/preview.png?x=4&y=4&w=6&h=6&tile=16&coords=1&grid=1`,
      );
      assert.equal(prevRes.status, 200);
      const prevPng = PNG.sync.read(Buffer.from(await prevRes.arrayBuffer()));
      assert.equal(prevPng.width, 20 + 6 * 16);
      assert.equal(prevPng.height, 14 + 6 * 16);

      const palPngRes = await fetch(`${baseUrl}/api/ai/palette.png?kind=tile&file=E1_CastleLore`);
      assert.equal(palPngRes.status, 200);
      const palPng = PNG.sync.read(Buffer.from(await palPngRes.arrayBuffer()));
      assert.equal(palPng.width, 8 * 48);
      assert.ok(palPng.height >= 48);

      // 로어성(E1_CastleLore)의 표준 아틀라스 개구부 타일(#344~#349) 및 L5 region 10(OPENING) 검증
      const barsCell = (await (
        await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=ground&x=44&y=9&w=1&h=1`)
      ).json()) as { rows: number[][] };
      assert.equal(barsCell.rows[0][0], 1536 + 344, '(44, 9) 창살이 A5#344 이어야 함');

      const barsTileCell = (await (
        await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=tile&x=44&y=9&w=1&h=1`)
      ).json()) as { rows: number[][] };
      assert.equal(barsTileCell.rows[0][0], 55, '(44, 9) 창살이 town[55] 로 역산되어야 함');

      const counterCell = (await (
        await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=ground&x=11&y=27&w=1&h=1`)
      ).json()) as { rows: number[][] };
      assert.equal(counterCell.rows[0][0], 1536 + 345, '(11, 27) 카운터가 A5#345 이어야 함');

      const windowCell = (await (
        await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=ground&x=18&y=51&w=1&h=1`)
      ).json()) as { rows: number[][] };
      assert.equal(windowCell.rows[0][0], 1536 + 348, '(18, 51) 창문이 A5#348 이어야 함');

      const barsPngRes = await fetch(`${baseUrl}/api/ai/tile.png?a5=344`);
      assert.equal(barsPngRes.status, 200);
      const barsPng = PNG.sync.read(Buffer.from(await barsPngRes.arrayBuffer()));
      assert.equal(barsPng.width, 48);
      assert.equal(barsPng.height, 48);
      let nonZeroPixels = 0;
      for (let i = 0; i < barsPng.data.length; i += 4) {
        if (barsPng.data[i] + barsPng.data[i + 1] + barsPng.data[i + 2] > 0) nonZeroPixels++;
      }
      assert.ok(nonZeroPixels > 500, 'A5#344 창살 타일이 아틀라스에 베이크되어 있어야 함');

      const castleVal = (await (await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/validate`)).json()) as {
        ok: boolean;
        issues: unknown[];
      };
      assert.equal(castleVal.ok, true);
      assert.equal(castleVal.issues.length, 0);

      const openingRegEdit = await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/edit`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          ops: [{ op: 'set', layer: 'region', x: 5, y: 5, action: 'OPENING' }],
        }),
      });
      assert.equal(openingRegEdit.status, 200);
      const openingRegJson = (await openingRegEdit.json()) as { ok: boolean; warnings: string[] };
      assert.equal(openingRegJson.ok, true);
      assert.equal(openingRegJson.warnings.length, 0);
      const regAfter = (await (
        await fetch(`${baseUrl}/api/ai/maps/E1_CastleLore/region?layer=region&x=5&y=5&w=1&h=1`)
      ).json()) as { rows: number[][] };
      assert.equal(regAfter.rows[0][0], 10, 'region action:"OPENING" 이 L5=10 으로 저장되어야 함');

      // 새 Lore2026 맵 생성 + MapInfos + tiletable + cm2 자동 등록 확인
      const createRes = await fetch(`${baseUrl}/api/ai/maps`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          episode: 1,
          key: 'SecretCave',
          type: 'den',
          title: '비밀 동굴',
          width: 20,
          height: 15,
        }),
      });
      assert.equal(createRes.status, 201);
      const createJson = (await createRes.json()) as {
        ok: boolean;
        file: string;
        registered: { name: string; id: number };
        cm2Created: string;
      };
      assert.equal(createJson.registered.id, 70);
      assert.equal(createJson.file, 'Map070.json');
      assert.equal(createJson.registered.name, 'E1_SecretCave');
      assert.equal(createJson.cm2Created, 'ep1/SecretCave.cm2');
      assert.ok(fs.existsSync(path.join(tmpRoot, 'ep1/SecretCave.cm2')));

      const valNewRes = await fetch(`${baseUrl}/api/ai/maps/E1_SecretCave/validate`);
      const valNewJson = (await valNewRes.json()) as { ok: boolean; issues: unknown[] };
      assert.equal(valNewJson.ok, true);
      assert.equal(valNewJson.issues.length, 0);
      console.log('   ✓ OpenAPI REST 엔드포인트(요약·원작타일 편집·다중페이지 A5·PNG·신규 맵 등록) 전부 통과!');

      // 3) MCP stdio 서버 실제 연결 테스트
      console.log('3) MCP 서버(mcp/server.mjs) stdio JSON-RPC 통합 검증...');
      const transport = new StdioClientTransport({
        command: process.execPath,
        args: [path.join(ROOT, 'mcp/server.mjs')],
        env: {
          ...process.env,
          LORE_EDITOR_URL: baseUrl,
        },
      });
      const client = new Client({ name: 'editor-test-client', version: '1.0.0' });
      await client.connect(transport);
      try {
        const toolsRes = await client.listTools();
        assert.equal(toolsRes.tools.length, 18, `MCP 도구 18종이 등록되어야 함 (실제: ${toolsRes.tools.length})`);

        const mcpEdit = await client.callTool({
          name: 'edit_map',
          arguments: {
            file: 'E1_SecretCave',
            ops: [
              { op: 'rect', layer: 'tile', x: 2, y: 2, w: 4, h: 4, tile: 44 },
              { op: 'set', layer: 'tile', x: 3, y: 3, tile: 53 }, // 동굴 푯말
            ],
          },
        });
        assert.ok(!mcpEdit.isError, 'MCP edit_map 성공');

        const mcpRead = await client.callTool({
          name: 'read_region',
          arguments: {
            file: 'E1_SecretCave',
            layer: 'tile',
            x: 2,
            y: 2,
            w: 3,
            h: 3,
          },
        });
        assert.ok(!mcpRead.isError);
        const readPayload = JSON.parse(
          ((mcpRead.content as { type: string; text?: string }[])[0]?.text) ?? '{}',
        ) as { rows: number[][] };
        assert.equal(readPayload.rows[1][1], 53);

        const mcpPreview = await client.callTool({
          name: 'preview',
          arguments: { file: 'E1_SecretCave', x: 0, y: 0, w: 10, h: 10, tile: 16 },
        });
        assert.ok(!mcpPreview.isError);
        const imgContent = (mcpPreview.content as { type: string; mimeType?: string }[])[0];
        assert.equal(imgContent.type, 'image');
        assert.equal(imgContent.mimeType, 'image/png');
        console.log('   ✓ MCP stdio 도구 18종 조회·편집·이미지 반환 전부 통과!');
      } finally {
        await client.close();
      }
    } finally {
      await new Promise<void>((resolve) => srv.close(() => resolve()));
    }
  } finally {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  }

  console.log('\n모든 검증 통과!');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
