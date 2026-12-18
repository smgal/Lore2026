import { defineConfig, type Plugin, type Connect } from 'vite';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { handleAiApi } from './server/ai_api';
import {
  createStore,
  listMapFiles,
  mapPath,
  readTileTable,
  revOf,
  safeJoin,
  touchUiCurrent,
} from './server/store';
import { readBody, sendError, sendJson } from './server/util';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
// 대상 assets 디렉토리. 기본은 lore2026_app/assets 이며 LORE_ASSETS(또는 HADAR_ASSETS)로 변경 가능.
const ASSETS_DIR = path.resolve(
  ROOT,
  process.env.LORE_ASSETS ?? process.env.HADAR_ASSETS ?? '../../lore2026_app/assets',
);
const GUIDE_PATH = path.join(ROOT, 'AI_GUIDE.md');
const store = createStore(ASSETS_DIR);

export function createApiMiddleware(customStore = store, customGuidePath = GUIDE_PATH): Connect.NextHandleFunction {
  return (req, res, next) => {
    void (async () => {
      const url = new URL(req.url ?? '/', 'http://localhost');
      const route = url.pathname;

      try {
        decodeURI(route);
      } catch {
        sendError(res, 400, `URL 인코딩이 잘못됨: ${route}`, '경로의 % 시퀀스를 확인할 것');
        return;
      }

      // AI 용 시맨틱 API (/api/ai/*)
      if (await handleAiApi(customStore, req, res, url, customGuidePath)) return;

      // ── 이하 에디터 UI 용 저수준 API ──
      if (route === '/api/maps' && req.method === 'GET') {
        if (!fs.existsSync(customStore.mapsDir)) {
          sendError(res, 500, `maps 디렉토리를 찾을 수 없음: ${customStore.mapsDir}`);
          return;
        }
        const { maps, mapInfos } = listMapFiles(customStore);
        const tileTable = readTileTable(customStore);
        sendJson(res, 200, { assetsDir: customStore.assetsDir, aiApi: '/api/ai', maps, mapInfos, tileTable });
        return;
      }

      if (route === '/api/map/rev' && req.method === 'GET') {
        const file = url.searchParams.get('file') ?? '';
        const p = mapPath(customStore, file);
        if (!p || !fs.existsSync(p)) {
          sendError(res, 404, `파일 없음: ${file}`);
          return;
        }
        touchUiCurrent(file);
        sendJson(res, 200, { rev: revOf(p) });
        return;
      }

      if (route === '/api/map') {
        const file = url.searchParams.get('file') ?? '';
        const p = mapPath(customStore, file);
        if (!p) {
          sendError(res, 400, `잘못된 파일 이름: ${file}`);
          return;
        }
        if (req.method === 'GET') {
          if (!fs.existsSync(p)) {
            sendError(res, 404, `파일 없음: ${file}`);
            return;
          }
          touchUiCurrent(file);
          res.statusCode = 200;
          res.setHeader('Content-Type', 'application/json; charset=utf-8');
          res.setHeader('X-Map-Rev', revOf(p));
          res.end(fs.readFileSync(p));
          return;
        }
        if (req.method === 'PUT') {
          const body = await readBody(req);
          try {
            JSON.parse(body);
          } catch (e) {
            sendError(res, 400, `유효하지 않은 JSON: ${e}`);
            return;
          }
          const expected = url.searchParams.get('rev');
          const force = url.searchParams.get('force') === '1';
          if (expected && !force && fs.existsSync(p) && revOf(p) !== expected) {
            sendJson(res, 409, {
              error: '파일이 외부에서 변경됨 (AI API 또는 다른 편집기)',
              currentRev: revOf(p),
            });
            return;
          }
          const tmp = p + '.tmp';
          fs.writeFileSync(tmp, body, 'utf-8');
          fs.renameSync(tmp, p);
          sendJson(res, 200, { ok: true, bytes: Buffer.byteLength(body), rev: revOf(p) });
          return;
        }
      }

      if (route === '/api/image' && req.method === 'GET') {
        const file = url.searchParams.get('file') ?? '';
        const p = file.endsWith('.png') ? safeJoin(customStore.imagesDir, file) : null;
        if (!p || !fs.existsSync(p)) {
          sendError(res, 404, `이미지 없음: ${file}`);
          return;
        }
        res.statusCode = 200;
        res.setHeader('Content-Type', 'image/png');
        res.end(fs.readFileSync(p));
        return;
      }

      if (route.startsWith('/api/')) {
        sendError(
          res,
          405,
          `지원하지 않는 메서드 또는 경로: ${req.method} ${route}`,
          'GET /api/ai 에서 사용 가능한 엔드포인트 확인',
        );
        return;
      }

      next();
    })().catch((e) => sendError(res, 500, String(e)));
  };
}

function apiPlugin(): Plugin {
  const handler = createApiMiddleware();
  return {
    name: 'lore-fs-api',
    configureServer(server) {
      server.middlewares.use(handler);
    },
    configurePreviewServer(server) {
      server.middlewares.use(handler);
    },
  };
}

export default defineConfig({
  plugins: [apiPlugin()],
  server: { port: Number(process.env.PORT) || 5310 },
});
