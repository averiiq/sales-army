import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = rel => fs.readFileSync(path.join(root, rel), 'utf8');
const readBin = rel => fs.readFileSync(path.join(root, rel));

function pngDimensions(buf) {
  assert.equal(buf.subarray(0, 8).toString('hex'), '89504e470d0a1a0a', 'valid PNG signature');
  return { width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) };
}

const LEGAL_PAGES = [
  ['legal.html', '/legal'],
  ['privacy-policy.html', '/privacy-policy'],
  ['terms.html', '/terms'],
  ['refund-policy.html', '/refund-policy'],
  ['shipping-policy.html', '/shipping-policy'],
  ['cookie-policy.html', '/cookie-policy'],
  ['acceptable-use.html', '/acceptable-use'],
  ['security.html', '/security'],
  ['contact.html', '/contact'],
];

const FORBIDDEN_DUMMY_PATTERNS = [
  /U72900/i,
  /27AABCS/i,
  /07AABCA1234/i,
  /Vikramaditya/i,
  /Vashi Infotech/i,
  /98200\s*54321/,
  /98230\s*11928/,
  /1800-266-9988/,
  /salesarmy\.saas/i,
  /salesarmy@icici/i,
  /agarwaltraders@upi/i,
  /\bSQLite\b/i,
  /rugged van/i,
  /agency code/i,
  /lorem ipsum/i,
  /\bTODO\b/,
];

test('required SEO, GEO, AEO, social asset, and legal pages exist', () => {
  for (const rel of [
    'index.html', 'styles.css', 'robots.txt', 'sitemap.xml', 'llms.txt', 'llms-full.txt',
    'site.webmanifest', '404.html', 'favicon.ico', '_headers', '.assetsignore', 'wrangler.jsonc',
    'assets/og-image.png', 'assets/logo-square.png', 'assets/apple-touch-icon.png',
    'assets/icon-192.png', 'assets/icon-512.png', 'assets/favicon-32.png', 'assets/logo.svg',
    ...LEGAL_PAGES.map(([file]) => file),
  ]) {
    assert.equal(fs.existsSync(path.join(root, rel)), true, `missing ${rel}`);
  }
});

test('raster Open Graph and icon dimensions match metadata declarations', () => {
  assert.deepEqual(pngDimensions(readBin('assets/og-image.png')), { width: 1200, height: 630 });
  assert.deepEqual(pngDimensions(readBin('assets/logo-square.png')), { width: 512, height: 512 });
  assert.deepEqual(pngDimensions(readBin('assets/apple-touch-icon.png')), { width: 180, height: 180 });
  assert.deepEqual(pngDimensions(readBin('assets/icon-192.png')), { width: 192, height: 192 });
  assert.deepEqual(pngDimensions(readBin('assets/icon-512.png')), { width: 512, height: 512 });
  assert.deepEqual(pngDimensions(readBin('assets/favicon-32.png')), { width: 32, height: 32 });
});

test('wrangler.jsonc uses 404-page handling and .assetsignore excludes test files', () => {
  const wrangler = read('wrangler.jsonc');
  assert.match(wrangler, /"not_found_handling"\s*:\s*"404-page"/);
  const ignore = read('.assetsignore').split(/\r?\n/).map(s => s.trim());
  assert.ok(ignore.includes('test'));
  assert.ok(ignore.includes('wrangler.jsonc'));
});

test('no website page or AI feed contains dummy, placeholder, or contradictory data', () => {
  const files = ['index.html', '404.html', 'llms.txt', 'llms-full.txt', ...LEGAL_PAGES.map(([f]) => f)];
  for (const rel of files) {
    const content = read(rel);
    for (const pattern of FORBIDDEN_DUMMY_PATTERNS) {
      assert.doesNotMatch(content, pattern, `${rel} matched forbidden pattern ${pattern}`);
    }
  }
  const home = read('index.html');
  assert.doesNotMatch(home, /<li><svg class="ic"><use href="#i-check"\/><\/svg>1 user<\/li>/);
  assert.match(home, /Up to 2 users/);
});

test('all legal pages have canonical, OG, Twitter, valid JSON-LD, and working internal links', () => {
  const validRoutes = new Set(['/', '/#how', '/#features', '/#app', '/#roles', '/#pricing', '/#about', '/#faq', '/#contact', ...LEGAL_PAGES.map(([, u]) => u)]);
  for (const [file, route] of LEGAL_PAGES) {
    const html = read(file);
    assert.match(html, /<html lang="en-IN">/);
    assert.match(html, /<meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1">/);
    assert.match(html, new RegExp(`<link rel="canonical" href="https://salesarmy\\.in${route}">`));
    assert.match(html, /<meta property="og:image" content="https:\/\/salesarmy\.in\/assets\/og-image\.png">/);
    assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
    assert.equal((html.match(/<h1[\s>]/g) || []).length, 1, `${file} has exactly one H1`);

    const match = html.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/);
    assert.ok(match, `${file} has JSON-LD`);
    const doc = JSON.parse(match[1]);
    assert.ok(Array.isArray(doc['@graph']) && doc['@graph'].length >= 2);
    assert.ok(doc['@graph'].some(n => n['@type'] === 'BreadcrumbList'));

    for (const hrefMatch of html.matchAll(/href="(\/[^"]*)"/g)) {
      const target = hrefMatch[1];
      assert.ok(
        validRoutes.has(target) || fs.existsSync(path.join(root, target.replace(/^\//, ''))),
        `${file} links to valid internal target: ${target}`
      );
    }
  }
});

test('index.html has complete SEO, Open Graph, Twitter, hreflang, and manifest tags', () => {
  const html = read('index.html');
  assert.match(html, /<html lang="en-IN">/);
  assert.match(html, /<meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1">/);
  assert.match(html, /<link rel="canonical" href="https:\/\/salesarmy\.in\/">/);
  assert.match(html, /<link rel="alternate" hreflang="en-IN" href="https:\/\/salesarmy\.in\/">/);
  assert.match(html, /<link rel="alternate" hreflang="x-default" href="https:\/\/salesarmy\.in\/">/);
  assert.match(html, /<link rel="alternate" type="text\/markdown"[^>]*href="https:\/\/salesarmy\.in\/llms\.txt">/);
  assert.match(html, /<link rel="manifest" href="\/site\.webmanifest">/);
  assert.match(html, /<meta property="og:image" content="https:\/\/salesarmy\.in\/assets\/og-image\.png">/);
  assert.match(html, /<meta property="og:image:width" content="1200">/);
  assert.match(html, /<meta property="og:image:height" content="630">/);
  assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
  assert.match(html, /<meta name="twitter:image" content="https:\/\/salesarmy\.in\/assets\/og-image\.png">/);
  assert.equal((html.match(/<h1[\s>]/g) || []).length, 1, 'exactly one H1');
});

test('JSON-LD knowledge graph is valid and matches visible FAQ and HowTo content', () => {
  const html = read('index.html');
  const match = html.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/);
  assert.ok(match, 'JSON-LD script present');
  const doc = JSON.parse(match[1]);
  const graph = doc['@graph'];
  assert.ok(Array.isArray(graph));

  const byType = type => graph.find(node => node['@type'] === type);
  const org = byType('Organization');
  const site = byType('WebSite');
  const page = byType('WebPage');
  const app = byType('SoftwareApplication');
  const howto = byType('HowTo');
  const faq = byType('FAQPage');

  assert.ok(org && org.logo?.url === 'https://salesarmy.in/assets/logo-square.png');
  assert.ok(site && site.url === 'https://salesarmy.in/');
  assert.ok(page && page.speakable?.cssSelector?.length >= 3);
  assert.ok(app && app.offers?.offers?.length === 6);
  assert.equal(howto.step.length, 4);

  // Verify visible <details> FAQs match FAQPage JSON-LD 1:1
  const visibleFaqs = [...html.matchAll(/<details>\s*<summary>([\s\S]*?)<\/summary>\s*<p>([\s\S]*?)<\/p>\s*<\/details>/g)]
    .map(m => ({ q: m[1].trim(), a: m[2].trim() }));
  assert.equal(visibleFaqs.length, 8);
  assert.equal(faq.mainEntity.length, visibleFaqs.length);
  for (let i = 0; i < visibleFaqs.length; i++) {
    assert.equal(faq.mainEntity[i].name, visibleFaqs[i].q);
    assert.equal(faq.mainEntity[i].acceptedAnswer.text, visibleFaqs[i].a);
  }
});

test('robots.txt, sitemap.xml, llms.txt, llms-full.txt and site.webmanifest are valid', () => {
  const robots = read('robots.txt');
  for (const bot of ['Googlebot', 'Bingbot', 'OAI-SearchBot', 'PerplexityBot', 'ClaudeBot', 'Google-Extended']) {
    assert.match(robots, new RegExp(`User-agent:\\s*${bot}`), `robots.txt mentions ${bot}`);
  }
  assert.match(robots, /Sitemap:\s*https:\/\/salesarmy\.in\/sitemap\.xml/);

  const sitemap = read('sitemap.xml');
  assert.match(sitemap, /<loc>https:\/\/salesarmy\.in\/<\/loc>/);
  assert.match(sitemap, /<image:loc>https:\/\/salesarmy\.in\/assets\/og-image\.png<\/image:loc>/);
  for (const [, route] of LEGAL_PAGES) {
    assert.match(sitemap, new RegExp(`<loc>https://salesarmy\\.in${route}</loc>`), `sitemap includes ${route}`);
  }

  const llms = read('llms.txt');
  const llmsFull = read('llms-full.txt');
  for (const text of [llms, llmsFull]) {
    assert.match(text, /₹399/);
    assert.match(text, /₹599/);
    assert.match(text, /₹899/);
    assert.match(text, /\+91 97169 80633/);
    assert.match(text, /hello@salesarmy\.in/);
    assert.match(text, /https:\/\/salesarmy\.in\/privacy-policy/);
    assert.match(text, /https:\/\/salesarmy\.in\/terms/);
  }

  const manifest = JSON.parse(read('site.webmanifest'));
  assert.equal(manifest.short_name, 'SalesArmy');
  assert.ok(Array.isArray(manifest.icons) && manifest.icons.length >= 2);
  for (const icon of manifest.icons) {
    assert.equal(fs.existsSync(path.join(root, icon.src.replace(/^\//, ''))), true, `manifest icon exists: ${icon.src}`);
  }

  assert.match(read('404.html'), /<meta name="robots" content="noindex, follow">/);
});
