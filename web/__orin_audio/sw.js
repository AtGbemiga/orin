/* Same-origin audio proxy: HTML <audio> cannot set ngrok/auth headers.
   This SW streams /ytmusic/play/* with those headers so playback can start
   without downloading the whole file into a blob first. */
/* eslint-disable no-restricted-globals */

const CONFIG_KEY = 'orin-stream-config';

/** @type {{ baseUrl: string, authHeader: string }} */
let config = { baseUrl: '', authHeader: '' };

async function loadConfig() {
  try {
    const cache = await caches.open(CONFIG_KEY);
    const res = await cache.match('/config.json');
    if (!res) return;
    const data = await res.json();
    if (data && typeof data.baseUrl === 'string') {
      config = {
        baseUrl: data.baseUrl.replace(/\/+$/, ''),
        authHeader: typeof data.authHeader === 'string' ? data.authHeader : '',
      };
    }
  } catch (_) {
    /* keep in-memory config */
  }
}

async function saveConfig(next) {
  config = {
    baseUrl: String(next.baseUrl || '').replace(/\/+$/, ''),
    authHeader: typeof next.authHeader === 'string' ? next.authHeader : '',
  };
  const cache = await caches.open(CONFIG_KEY);
  await cache.put(
    '/config.json',
    new Response(JSON.stringify(config), {
      headers: { 'Content-Type': 'application/json' },
    }),
  );
}

self.addEventListener('install', (event) => {
  event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      await loadConfig();
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('message', (event) => {
  const data = event.data;
  if (!data || data.type !== 'orin-config') return;
  event.waitUntil(saveConfig(data.payload || {}));
});

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  const match = url.pathname.match(/^\/__orin_audio\/play\/([A-Za-z0-9_-]+)$/);
  if (!match) return;

  const videoId = match[1];
  event.respondWith(proxyPlay(videoId));
});

async function proxyPlay(videoId) {
  if (!config.baseUrl) {
    await loadConfig();
  }
  if (!config.baseUrl) {
    return jsonError(503, 'Stream proxy is not configured');
  }

  const upstream = `${config.baseUrl}/ytmusic/play/${encodeURIComponent(videoId)}`;
  const headers = {
    'ngrok-skip-browser-warning': 'true',
  };
  if (config.authHeader) {
    headers['X-YTMusic-Auth'] = config.authHeader;
  }

  let res;
  try {
    res = await fetch(upstream, {
      method: 'GET',
      headers,
      credentials: 'include',
      mode: 'cors',
    });
  } catch (err) {
    return jsonError(502, `Upstream fetch failed: ${err}`);
  }

  if (!res.ok) {
    const text = await res.text();
    let message = text.slice(0, 800);
    try {
      const body = JSON.parse(text);
      if (body && body.message) message = String(body.message);
    } catch (_) {
      /* keep raw */
    }
    return jsonError(res.status, message || `Upstream HTTP ${res.status}`);
  }

  const contentType = res.headers.get('Content-Type') || 'audio/mp4';
  const outHeaders = {
    'Content-Type': contentType,
    'Cache-Control': 'no-store',
  };
  const length = res.headers.get('Content-Length');
  if (length) outHeaders['Content-Length'] = length;

  return new Response(res.body, {
    status: 200,
    headers: outHeaders,
  });
}

function jsonError(status, message) {
  return new Response(JSON.stringify({ ok: false, message }), {
    status,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
  });
}
