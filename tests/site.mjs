// node tests/site.mjs [site-directory] [preview-directory] [--metadata]
// Pass the directory produced by scripts/site-previews.sh to check compiler output.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';

const args = process.argv.slice(2);
const metadata = args.includes('--metadata');
const paths = args.filter(arg => arg !== '--metadata');
assert(paths.length <= 2, 'expected [site-directory] [preview-directory] [--metadata]');
const [site = '_site', previews] = paths;
const read = file => readFileSync(file, 'utf8');
const base = new URL('https://horv.co/phase8/');

// A reader for the explicitly nested markup emitted by site/render.lua, not an
// HTML conformance checker. Keep text nodes (including whitespace) for code.
const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: '\u00a0' };
const decode = s => s.replace(/&(amp|lt|gt|quot|apos|nbsp|#\d+|#x[\da-f]+);/gi,
  (_, ref) => entities[ref.toLowerCase()] ?? String.fromCodePoint(Number(ref.slice(1).replace(/^x/i, '0x'))));
const voidTags = new Set('area base br col embed hr img input link meta param source track wbr'.split(' '));
function parse(html) {
  const root = { children: [] }, stack = [root];
  for (const [token] of html.matchAll(/<!--[\s\S]*?-->|<![^>]*>|<\/?[a-z](?:[^>'"]|"[^"]*"|'[^']*')*>|[^<]+|</gi)) {
    if (token.startsWith('<!')) continue;
    const tag = /^<(\/?)([\w:-]+)/.exec(token);
    if (!tag) { stack.at(-1).children.push(decode(token)); continue; }
    const name = tag[2].toLowerCase();
    if (tag[1]) {
      const i = stack.findLastIndex(node => node.name === name);
      if (i > 0) stack.length = i;
      continue;
    }
    const attrs = Object.create(null);
    for (const [, key, dq, sq, bare] of token.slice(tag[0].length, -1).matchAll(/([^\s=/>]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+)))?/g)) {
      attrs[key.toLowerCase()] = decode(dq ?? sq ?? bare ?? '');
    }
    const node = { name, attrs, children: [] };
    stack.at(-1).children.push(node);
    if (!voidTags.has(name) && !token.endsWith('/>')) stack.push(node);
  }
  return root;
}
function* elements(node) {
  for (const child of node.children) if (typeof child !== 'string') {
    yield child;
    yield* elements(child);
  }
}
const text = node => typeof node === 'string' ? node : node.name === 'button' ? '' : node.children.map(text).join('');
const tags = (node, name) => [...elements(node)].filter(el => el.name === name);
function single(items, label) {
  assert.equal(items.length, 1, `expected one ${label}; found ${items.length}`);
  return items[0];
}
function* files(dir = '') {
  for (const entry of readdirSync(path.join(site, dir), { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) yield* files(file);
    else yield file;
  }
}
const docs = new Map();
for (const file of files()) if (file.endsWith('.html')) {
  const root = parse(read(path.join(site, file)));
  const ids = new Map();
  for (const el of elements(root)) if ('id' in el.attrs) {
    assert(!ids.has(el.attrs.id), `${file}: duplicate id ${el.attrs.id}`);
    ids.set(el.attrs.id, el);
  }
  docs.set(file, { root, ids });
}
function checkLink(file, ref) {
  const url = new URL(ref, new URL(file, base));
  if (url.origin !== base.origin) return; // Never fetch external URLs.
  const pathname = decodeURIComponent(url.pathname);
  assert(pathname.startsWith(base.pathname), `${file}: ${ref} escapes project prefix`);
  const relative = pathname.slice(base.pathname.length);
  const dest = path.posix.normalize(relative + (pathname.endsWith('/') ? 'index.html' : ''));
  assert(dest !== '..' && !dest.startsWith('../'), `${file}: invalid local path ${ref}`);
  assert(statSync(path.join(site, dest), { throwIfNoEntry: false })?.isFile(), `${file}: missing target ${ref}`);
  if (url.hash && docs.has(dest)) {
    const id = decodeURIComponent(url.hash.slice(1));
    assert(docs.get(dest).ids.has(id), `${file}: missing anchor ${ref}`);
  }
}
for (const [file, { root }] of docs) {
  for (const paragraph of tags(root, 'p')) {
    for (const inline of tags(paragraph, 'code')) {
      assert(!/^(phase8|npm|uv|luarocks|luau-lsp|fennel-ls)\s/.test(text(inline)), `${file}: put ${text(inline)} in a copyable command block`);
    }
  }
  for (const menu of tags(root, 'nav').filter(n => n.attrs['aria-label'] === 'Documentation')) {
    const branch = href => single(tags(menu, 'li').filter(li => li.children.some(a => a.name === 'a' && a.attrs.href === href)), `${file}: ${href} branch`);
    assert.equal(tags(branch('languages.html'), 'a').filter(a => a.attrs.href.startsWith('guide-')).length, 8);
    for (const child of ['tools','modules','assets']) assert(tags(branch('package.html'), 'a').some(a => a.attrs.href === `${child}.html`));
    const current = single(tags(menu, 'a').filter(a => a.attrs['aria-current'] === 'page'), `${file}: current page`);
    assert.equal(current.attrs.href, file);
    for (const heading of [...tags(root,'h2'), ...tags(root,'h3')].filter(h => h.attrs.id)) {
      assert(tags(branch(file), 'a').some(a => a.attrs.href === `#${heading.attrs.id}`), `${file}: missing ${heading.attrs.id} in page outline`);
    }
  }
  let redirect = false;
  for (const { attrs, name } of elements(root)) {
    for (const key of ['href', 'src', 'poster']) if (key in attrs) checkLink(file, attrs[key]);
    if (name === 'meta' && attrs['http-equiv']?.toLowerCase() === 'refresh') {
      const target = /^\s*0\s*;\s*url\s*=\s*(.+)$/i.exec(attrs.content);
      assert(target, `${file}: malformed redirect`);
      checkLink(file, target[1]);
      redirect = true;
    }
  }
  if (metadata && !redirect) {
    const head = single(tags(root, 'head'), `${file}: head`);
    assert(text(single(tags(head, 'title'), `${file}: title`)).trim(), `${file}: empty title`);
    const meta = (attr, key) => {
      const tag = single(tags(head, 'meta').filter(el => el.attrs[attr] === key), `${file}: ${key}`);
      assert(tag.attrs.content?.trim(), `${file}: empty ${key}`);
      return tag.attrs.content;
    };
    for (const key of ['viewport', 'description']) meta('name', key);
    for (const key of ['og:type', 'og:title', 'og:description', 'og:image:alt']) meta('property', key);
    const canonical = single(tags(head, 'link').filter(el => el.attrs.rel?.split(/\s+/).includes('canonical')), `${file}: canonical URL`);
    assert.equal(canonical.attrs.href, new URL(file, base).href, `${file}: wrong canonical URL`);
    assert.equal(meta('property', 'og:url'), canonical.attrs.href, `${file}: wrong Open Graph URL`);
    const image = new URL(meta('property', 'og:image'));
    assert.equal(image.origin, base.origin, `${file}: expected a local Open Graph image`);
    checkLink(file, image.href);
  }
}
const packaging = docs.get('package.html');
const config = read(new URL('../site/snippets/phase8.config.lua', import.meta.url));
assert(packaging && tags(packaging.root, 'pre').some(pre => text(pre) === config), 'package.html: missing verbatim phase8.config.lua');
assert(packaging.ids.has('config-reference'), 'package.html: missing configuration reference');
const spriteConfig = read(new URL('../examples/kenney-assets/phase8.config.lua', import.meta.url));
const assets = docs.get('assets.html');
assert(assets && tags(assets.root, 'pre').some(pre => text(pre) === spriteConfig), 'assets.html: use the playable sprite example manifest');
for (const id of ['sprites','audio','sprite-types']) {
  assert(assets.ids.has(id) && packaging.ids.has(id), `keep existing asset links for #${id}`);
}
const fullConfig = read(new URL('../site/snippets/phase8.full.config.lua', import.meta.url));
assert(fullConfig.split('\n').every(line => line.length <= 32), 'keep full config lines short enough for a phone');
assert(tags(packaging.root, 'pre').some(pre => text(pre) === fullConfig), 'package.html: missing copyable full config');
const runner = read(new URL('../bin/phase8-run', import.meta.url));
const manifestTypes = read(new URL('../bindings/lua/phase8.config.d.lua', import.meta.url));
function configKeys(tableName) {
  const body = new RegExp(`local ${tableName} = \\{([^}]+)\\}`).exec(runner);
  assert(body, `cannot locate runner config schema: ${tableName}`);
  return [...body[1].matchAll(/(\w+)\s*=/g)].map(m => m[1]);
}
for (const [prefix, keys] of [['', configKeys('types')], ['tools.', configKeys('known')], ['processor.', ['command', 'preset', 'args']]]) {
  for (const key of keys) {
    assert(new RegExp(`\\b${key}\\s*=`).test(fullConfig), `package.html: missing config field ${prefix}${key}`);
    assert(new RegExp(`^---@field ${key}\\?? `, 'm').test(manifestTypes), `LuaLS: missing config field ${prefix}${key}`);
  }
}
const ball = docs.get('ball.html');
assert(ball, 'missing ball.html');
const languages = ['lua', 'teal', 'fennel', 'moonscript', 'yuescript', 'typescript', 'luau'];
for (const id of languages) {
  const guide = docs.get(`guide-${id}.html`).root;
  const configFile = single(tags(guide, 'figure').filter(f => tags(f, 'figcaption').some(c => text(c) === 'phase8.config.lua')), `${id} project file`);
  const expected = read(new URL(`../examples/${id}/phase8.config.lua`, import.meta.url));
  assert.equal(text(single(tags(configFile, 'code'), `${id} config code`)).trimEnd(), expected.trimEnd());
  const commands = tags(guide, 'pre').map(text).join('\n');
  for (const command of ['phase8 run', 'phase8 build']) assert(commands.split('\n').includes(command), `${id}: missing ${command}`);
}
function checkCounts(id, label) {
  const pair = /(\d+) tokens unminified, (\d+) tokens minified\b/.exec(label);
  assert(pair, `${id}: missing unminified and minified token counts`);
  if (!previews) return;
  const input = id === 'pico8' ? fileURLToPath(new URL('../examples/pico8/ball.p8', import.meta.url)) : path.join(previews, `${id}.lua`);
  const counts = execFileSync(fileURLToPath(new URL('../scripts/shrinko8', import.meta.url)),
    [input, '--minify-safe-only', '--input-count', '--count', '--parsable-count', '--no-count-compress'], { encoding: 'utf8' });
  assert.equal(pair[1], /^count:input:tokens:(\d+):/m.exec(counts)?.[1], `${id}: wrong unminified token count`);
  assert.equal(pair[2], /^count:None:tokens:(\d+):/m.exec(counts)?.[1], `${id}: wrong minified token count`);
}
const chooser = single(tags(ball.root, 'nav').filter(el => el.attrs.class?.split(/\s+/).includes('choices')), 'ball.html language selector');
const choices = tags(chooser, 'a');
for (const id of ['pico8', ...languages]) {
  single(choices.filter(el => el.attrs.href === `#${id}`), `ball.html selector link to ${id}`);
  const panel = ball.ids.get(id);
  assert(panel, `ball.html: missing ${id} panel`);
  if (id === 'pico8') {
    checkCounts(id, text(single(tags(panel, 'p').filter(p => text(p).startsWith('Native cartridge:')), 'native token counts')));
    continue;
  }
  const preview = single(tags(panel, 'details').filter(el => tags(el, 'summary').some(s => text(s).includes('game.pico.lua'))), `${id} compiled preview`);
  const label = text(single(tags(preview, 'summary'), `${id} preview label`));
  checkCounts(id, label);
  const pre = single(tags(preview, 'pre'), `${id} compiled code block`);
  const output = text(single(tags(pre, 'code'), `${id} compiled code`));
  assert(output.length, `${id}: empty compiled preview`);
  if (previews) assert.equal(output, read(path.join(previews, `${id}.lua`)), `${id}: compiled preview differs from compiler output`);
}
const index = docs.get('index.html');
assert(index, 'missing index.html');
if (previews) {
  const snippets = tags(index.root, 'pre').flatMap(pre => tags(pre, 'code').map(text));
  for (const file of [new URL('../site/snippets/floor.lua', import.meta.url), path.join(previews, 'floor.pico.lua')]) {
    const expected = read(file);
    assert(snippets.includes(expected), `index.html: missing verbatim ${file} snippet`);
  }
}
console.log(`Verified ${docs.size} documents and seven compiled previews${previews ? ' against build artifacts' : ' (pass preview-directory for exact comparison)'}.`);
