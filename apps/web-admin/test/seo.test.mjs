import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fork } from 'node:child_process';
import { once } from 'node:events';
import { fileURLToPath } from 'node:url';
import { resolvePublicPath, robotsTagForPath } from '../api/static.mjs';

const adminRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const mobileWebRoot = path.resolve(adminRoot, '..', 'mobile', 'web');
const readAdmin = rel => fs.readFileSync(path.join(adminRoot, rel), 'utf8');
const readMobileWeb = rel => fs.readFileSync(path.join(mobileWebRoot, rel), 'utf8');

test('web-admin serves robots.txt and sitemap.xml while keeping private routes noindex', () => {
  assert.equal(resolvePublicPath('/robots.txt'), 'robots.txt');
  assert.equal(resolvePublicPath('/sitemap.xml'), 'sitemap.xml');
  assert.equal(resolvePublicPath('/legal'), 'legal.html');
  assert.equal(robotsTagForPath('index.html'), 'noindex, nofollow, noarchive');
  assert.equal(robotsTagForPath('app.js'), 'noindex, nofollow, noarchive');
  assert.equal(robotsTagForPath('legal.html'), 'index, follow');

  const robots = readAdmin('robots.txt');
  assert.match(robots, /Allow:\s*\/legal/);
  assert.match(robots, /Disallow:\s*\/api\//);
  assert.match(robots, /Sitemap:\s*https:\/\/cms\.salesarmy\.in\/sitemap\.xml/);

  const sitemap = readAdmin('sitemap.xml');
  assert.match(sitemap, /<loc>https:\/\/cms\.salesarmy\.in\/legal<\/loc>/);
});

test('web-admin index.html blocks indexing while legal.html carries canonical SEO and schema without dummy data', () => {
  const adminHtml = readAdmin('index.html');
  assert.match(adminHtml, /<meta name="robots" content="noindex, nofollow, noarchive, nosnippet">/);
  for (const pattern of [/98230\s*11928/, /support@salesarmy\.saas/i, /27AABCS1429B1Z1/i, /salesarmy@icici/i]) {
    assert.doesNotMatch(adminHtml, pattern, `web-admin index.html cleared dummy value ${pattern}`);
  }

  const legalHtml = readAdmin('legal.html');
  assert.match(legalHtml, /<meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1">/);
  assert.match(legalHtml, /<link rel="canonical" href="https:\/\/cms\.salesarmy\.in\/legal">/);
  assert.match(legalHtml, /<meta property="og:url" content="https:\/\/cms\.salesarmy\.in\/legal">/);
  for (const pattern of [/U72900/i, /27AABCS/i, /Vikramaditya/i, /Vashi Infotech/i, /98200\s*54321/, /1800-266-9988/, /salesarmy\.saas/i, /SQLite/i]) {
    assert.doesNotMatch(legalHtml, pattern, `web-admin legal.html cleared dummy data ${pattern}`);
  }
  assert.match(legalHtml, /\+91 97169 80633/);
  assert.match(legalHtml, /hello@salesarmy\.in/);
  const match = legalHtml.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/);
  assert.ok(match, 'legal.html JSON-LD present');
  const parsed = JSON.parse(match[1]);
  assert.equal(parsed['@graph'][0]['@type'], 'WebPage');
  assert.equal(parsed['@graph'][1]['@type'], 'BreadcrumbList');
});

test('mobile web shell has SalesArmy branding, social tags and valid manifest', () => {
  const html = readMobileWeb('index.html');
  assert.doesNotMatch(html, /<title>sales_army<\/title>/);
  assert.match(html, /<title>SalesArmy/);
  assert.match(html, /<meta name="robots" content="noindex, nofollow">/);
  assert.match(html, /<meta property="og:image" content="https:\/\/salesarmy\.in\/assets\/og-image\.png">/);

  const manifest = JSON.parse(readMobileWeb('manifest.json'));
  assert.equal(manifest.short_name, 'SalesArmy');
  assert.equal(manifest.theme_color, '#0B1736');
  for (const icon of manifest.icons) {
    assert.equal(fs.existsSync(path.join(mobileWebRoot, icon.src)), true, `missing mobile icon ${icon.src}`);
  }
});

test('worker static handler sets X-Robots-Tag per route and serves robots.txt and sitemap.xml', async () => {
  const worker = (await import('../_worker.js')).default;
  const seenAssets = [];
  const env = {
    SUPABASE_URL: 'https://example.test',
    SUPABASE_ANON_KEY: 'anon',
    SUPABASE_SERVICE_ROLE_KEY: 'service',
    ASSETS: {
      fetch: async req => {
        const pathname = new URL(req.url).pathname;
        seenAssets.push(pathname);
        return new Response(`asset:${pathname}`, { status: 200 });
      },
    },
  };

  const home = await worker.fetch(new Request('https://cms.salesarmy.in/'), env);
  assert.equal(home.status, 200);
  assert.equal(home.headers.get('X-Robots-Tag'), 'noindex, nofollow, noarchive');

  const legal = await worker.fetch(new Request('https://cms.salesarmy.in/legal'), env);
  assert.equal(legal.status, 200);
  assert.equal(legal.headers.get('X-Robots-Tag'), 'index, follow');

  const robots = await worker.fetch(new Request('https://cms.salesarmy.in/robots.txt'), env);
  assert.equal(robots.status, 200);
  assert.equal(robots.headers.get('X-Robots-Tag'), 'all');

  const sitemap = await worker.fetch(new Request('https://cms.salesarmy.in/sitemap.xml'), env);
  assert.equal(sitemap.status, 200);
  assert.equal(sitemap.headers.get('X-Robots-Tag'), 'all');

  const apiPublic = await worker.fetch(new Request('https://cms.salesarmy.in/api/config/supabase'), env);
  assert.equal(apiPublic.status, 200);
  assert.equal(apiPublic.headers.get('X-Robots-Tag'), 'noindex, nofollow, noarchive');

  assert.deepEqual(seenAssets, ['/', '/legal', '/robots.txt', '/sitemap.xml']);
});

test('Node server.js serves robots.txt, sitemap.xml and X-Robots-Tag headers', async () => {
  const child = fork(path.join(adminRoot, 'server.js'), [], {
    env: {
      ...process.env,
      PORT: '0',
      HOST: '127.0.0.1',
      SUPABASE_URL: 'https://example.test',
      SUPABASE_ANON_KEY: 'anon',
      SUPABASE_SERVICE_ROLE_KEY: 'service',
    },
    stdio: ['ignore', 'ignore', 'ignore', 'ipc'],
  });
  try {
    const [{ port }] = await once(child, 'message');
    const base = `http://127.0.0.1:${port}`;

    const home = await fetch(`${base}/`);
    assert.equal(home.status, 200);
    assert.equal(home.headers.get('x-robots-tag'), 'noindex, nofollow, noarchive');

    const legal = await fetch(`${base}/legal`);
    assert.equal(legal.status, 200);
    assert.equal(legal.headers.get('x-robots-tag'), 'index, follow');

    const robots = await fetch(`${base}/robots.txt`);
    assert.equal(robots.status, 200);
    assert.match(robots.headers.get('content-type') || '', /text\/plain/);
    assert.match(await robots.text(), /Sitemap:\s*https:\/\/cms\.salesarmy\.in\/sitemap\.xml/);

    const sitemap = await fetch(`${base}/sitemap.xml`);
    assert.equal(sitemap.status, 200);
    assert.match(sitemap.headers.get('content-type') || '', /application\/xml/);
    assert.match(await sitemap.text(), /https:\/\/cms\.salesarmy\.in\/legal/);
  } finally {
    child.kill();
    await once(child, 'exit');
  }
});
