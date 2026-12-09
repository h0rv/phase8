// node tests/site.mjs [site-directory] [preview-directory] [--metadata]
// Pass the directory produced by scripts/site-previews.sh to check compiler output.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { runInNewContext } from 'node:vm';

const args = process.argv.slice(2);
const metadata = args.includes('--metadata');
const paths = args.filter(arg => arg !== '--metadata');
assert(paths.length <= 2, 'expected [site-directory] [preview-directory] [--metadata]');
const [site = '_site', previews] = paths;
const read = file => readFileSync(file, 'utf8');
const base = new URL('https://horv.co/phase8/');
const canonical = ['index.html', 'languages.html', 'package.html', 'ball.html', 'compatibility.html'];
const languages = ['lua', 'teal', 'fennel', 'moonscript', 'yuescript', 'typescript', 'luau'];
const guideIds = ['pico8', ...languages].map(id => `guide-${id}`);
const projectIds = ['tools', 'modules', 'assets'];
const parent = new WeakMap();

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
    parent.set(node, stack.at(-1));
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
  if (url.origin !== base.origin || ref === 'https://horv.co/cartty/') return; // Cartty is a separate site on the same domain.
  const pathname = decodeURIComponent(url.pathname);
  assert(pathname.startsWith(base.pathname), `${file}: ${ref} escapes project prefix`);
  const relative = pathname.slice(base.pathname.length);
  const dest = path.posix.normalize(relative + (pathname.endsWith('/') ? 'index.html' : ''));
  assert(dest !== '..' && !dest.startsWith('../'), `${file}: invalid local path ${ref}`);
  assert(statSync(path.join(site, dest), { throwIfNoEntry: false })?.isFile(), `${file}: missing target ${ref}`);
  if (canonical.includes(file) && docs.has(dest)) assert(canonical.includes(dest), `${file}: links through redirect ${ref}`);
  if (url.hash && docs.has(dest)) {
    const id = decodeURIComponent(url.hash.slice(1));
    assert(docs.get(dest).ids.has(id), `${file}: missing anchor ${ref}`);
  }
}
for (const file of canonical) assert(docs.has(file), `missing ${file}`);
const redirects = new Map();
for (const [file, { root }] of docs) {
  for (const paragraph of tags(root, 'p')) {
    for (const inline of tags(paragraph, 'code')) {
      assert(!/^(phase8|npm|uv|luarocks|luau-lsp|fennel-ls)\s/.test(text(inline)), `${file}: put ${text(inline)} in a copyable command block`);
    }
  }
  const menus = tags(root, 'nav').filter(n => n.attrs['aria-label'] === 'Documentation');
  if (canonical.includes(file)) {
    assert.deepEqual(menus.map(menu => parent.get(menu).name), ['aside', 'details'], `${file}: desktop and mobile menus`);
    assert(text(single(tags(parent.get(menus[1]), 'summary'), 'mobile menu label')).trim());
  }
  for (const menu of menus) {
    const list = single(menu.children.filter(el => ['ul', 'ol'].includes(el.name)), `${file}: contents list`);
    function entries(list) {
      const items = list.children.filter(el => typeof el !== 'string');
      for (const item of items) assert.equal(item.name, 'li', `${file}: invalid contents list item`);
      return items.map(item => [single(item.children.filter(el => el.name === 'a'), `${file}: contents link`).attrs.href, item]);
    }
    const branches = entries(list);
    assert.deepEqual(branches.map(([href]) => href).sort(), [...canonical].sort(), `${file}: top-level pages`);
    for (const [page, branch] of branches) {
      const sections = new Map();
      function subtree(item, ancestors = []) {
        for (const sub of item.children.filter(el => ['ul', 'ol'].includes(el.name))) {
          for (const [href, child] of entries(sub)) {
            const prefix = page === file ? '#' : `${page}#`;
            assert(href.startsWith(prefix) && href.length > prefix.length, `${file}: misplaced TOC link ${href} under ${page}`);
            const id = href.slice(prefix.length);
            assert(!sections.has(id), `${file}: duplicate TOC link ${href}`);
            sections.set(id, ancestors);
            subtree(child, [...ancestors, id]);
          }
        }
      }
      subtree(branch);
      if (page !== file) continue;
      const required = page === 'languages.html' ? guideIds : page === 'package.html' ? projectIds : [];
      for (const id of required) assert(sections.has(id), `${file}: missing #${id} in page outline`);
      for (const h of elements(root)) if (/^h[234]$/.test(h.name) && h.attrs.id) {
        const ancestors = sections.get(h.attrs.id);
        assert(ancestors, `${file}: missing #${h.attrs.id} in page outline`);
        for (let el = parent.get(h); el?.attrs; el = parent.get(el)) {
          if (required.includes(el.attrs.id)) assert(ancestors.includes(el.attrs.id), `${file}: #${h.attrs.id} outside #${el.attrs.id} in outline`);
        }
      }
    }
    const current = single(tags(menu, 'a').filter(a => a.attrs['aria-current'] === 'page'), `${file}: current page`);
    assert.equal(current.attrs.href, file);
  }
  let redirect = false;
  for (const { attrs, name } of elements(root)) {
    for (const key of ['href', 'src', 'poster']) if (key in attrs) checkLink(file, attrs[key]);
    if (name === 'meta' && attrs['http-equiv']?.toLowerCase() === 'refresh') {
      const target = /^\s*0\s*;\s*url\s*=\s*(.+)$/i.exec(attrs.content);
      assert(target, `${file}: malformed redirect`);
      checkLink(file, target[1]);
      assert(!redirect, `${file}: multiple redirects`);
      redirects.set(file, new URL(target[1], new URL(file, base)).href);
      redirect = true;
    }
  }
  assert.equal(!redirect, canonical.includes(file), `${file}: unexpected page type`);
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
function checkRedirect(file, target) {
  const expected = new URL(target, base).href;
  assert.equal(redirects.get(file), expected, `${file}: wrong refresh target`);
  assert(tags(docs.get(file).root, 'a').some(a => new URL(a.attrs.href, base).href === expected), `${file}: missing fallback link`);
}
for (const id of ['pico8', ...languages]) {
  checkRedirect(`guide-${id}.html`, `languages.html#guide-${id}`);
  checkRedirect(`${id}.html`, `ball.html#${id}`);
}
for (const id of projectIds) checkRedirect(`${id}.html`, `package.html#${id}`);
// A meta refresh cannot carry the incoming fragment. Run the redirect script
// with an old bookmarked URL; never navigate a browser or fetch the target.
function checkBookmark(file, hash, expected) {
  checkLink(file, expected); // A redirect to a missing fragment is still broken.
  const location = new URL(file + hash, base);
  location.replace = location.assign = ref => { location.href = new URL(ref, location); };
  const context = { location, URL };
  context.window = context;
  for (const script of tags(docs.get(file).root, 'script')) {
    const js = script.attrs.src ? read(path.join(site, script.attrs.src)) : text(script);
    runInNewContext(js, context, { timeout: 500 });
  }
  assert.equal(new URL(context.location.href ?? context.location, location).href, new URL(expected, base).href, `${file}${hash}: lost bookmark`);
}
for (const id of ['player', 'dev']) checkBookmark('tools.html', `#${id}`, `package.html#${id}`);
for (const id of ['sprites', 'audio', 'sprite-types']) checkBookmark('assets.html', `#${id}`, `package.html#${id}`);
for (const [old, fragment, page, group] of [
  ['modules', 'add-search-directories', 'package', 'modules'],
  ['guide-lua', 'optional-editor-setup', 'languages', 'guide-lua'],
  ['guide-luau', 'optional-type-check', 'languages', 'guide-luau'],
]) {
  const ids = docs.get(`${page}.html`).ids;
  const id = ids.has(`${group}-${fragment}`) ? `${group}-${fragment}` : fragment;
  assert(ids.has(id), `${old}.html#${fragment}: missing successor heading`);
  checkBookmark(`${old}.html`, `#${fragment}`, `${page}.html#${id}`);
}

const packaging = docs.get('package.html');
// A section can start with an anchored heading, or have its own wrapper.
function section(file, id) {
  const start = docs.get(file).ids.get(id);
  assert(start, `${file}: missing #${id}`);
  if (!/^h[1-6]$/.test(start.name)) return start;
  const siblings = parent.get(start).children;
  const children = [];
  for (const el of siblings.slice(siblings.indexOf(start) + 1)) {
    if (/^h[1-6]$/.test(el.name) && el.name <= start.name) break;
    children.push(el);
  }
  return { children };
}
const projectSection = id => section('package.html', id);
const config = read(new URL('../site/snippets/phase8.config.lua', import.meta.url));
assert(tags(projectSection('shrinko8'), 'pre').some(pre => text(pre) === config), 'package.html: missing verbatim phase8.config.lua');
assert(packaging.ids.has('config-reference'), 'package.html: missing configuration reference');
const spriteConfig = read(new URL('../examples/kenney-assets/phase8.config.lua', import.meta.url));
assert(tags(projectSection('sprites'), 'pre').some(pre => text(pre) === spriteConfig), 'package.html#sprites: use the playable sprite example manifest');
assert(tags(projectSection('modules'), 'pre').some(pre => text(pre).includes('require("game.physics")')), 'package.html#modules: missing module example');
assert(tags(projectSection('dev'), 'pre').some(pre => text(pre).trim() === 'phase8 dev'), 'package.html#dev: missing reload command');
for (const id of ['player', 'audio', 'sprite-types']) assert(tags(projectSection(id), 'p').length, `package.html#${id}: missing explanation`);
const fullConfig = read(new URL('../site/snippets/phase8.full.config.lua', import.meta.url));
assert(fullConfig.split('\n').every(line => line.length <= 32), 'keep full config lines short enough for a phone');
function checkFold(details) {
  assert(!('open' in details.attrs), 'long code starts folded');
  const summary = single(tags(details, 'summary'), 'fold label');
  assert.deepEqual(tags(summary, 'span').map(text), ['Show code', 'Hide code']);
}
const configFold = single(tags(projectSection('config-reference'), 'details'), 'long config fold');
checkFold(configFold);
assert.equal(text(single(tags(configFold, 'pre'), 'full config')), fullConfig);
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
const commands = node => tags(node, 'pre').flatMap(pre => text(pre).trim().split('\n'));
const entries = { pico8: 'ball.p8', lua: 'main.lua', fennel: 'main.fnl', teal: 'main.tl',
  moonscript: 'main.moon', yuescript: 'main.yue', typescript: 'main.ts', luau: 'main.luau' };
const example = (id, file) => read(new URL(`../examples/${id}/${file}`, import.meta.url));
// Downloads are still public URLs, not setup steps.
for (const file of ['bindings/lua/pico8.lua', 'bindings/teal/pico8.d.tl', 'bindings/luau/pico8.d.luau',
  'bindings/typescript/pico8.d.ts', 'examples/typescript/package-lock.json', 'examples/typescript/package.json',
  'examples/typescript/tsconfig.json', 'examples/teal/tlconfig.lua', 'examples/luau/darklua.json']) {
  assert.equal(read(path.join(site, 'files', path.basename(file))), read(new URL(`../${file}`, import.meta.url)));
}
for (const file of ['.luarc.json', 'luarc.json', 'pico8-globals.txt', 'flsproject.fnl']) checkLink('languages.html', `files/${file}`);
assert.deepEqual(commands(section('languages.html', 'editor')), ['phase8 editor']);
for (const id of ['pico8', ...languages]) {
  const guide = docs.get('languages.html').ids.get(`guide-${id}`);
  assert.equal(guide?.name, 'section', `languages.html: missing guide-${id} section`);
  const prose = tags(guide, 'p');
  assert(prose.length && tags(guide, 'a').some(a => a.attrs.href === `ball.html#${id}`), `${id}: missing guide body`);
  const expected = [`phase8 init ${id}`, ...(id === 'typescript' ? ['npm ci'] : []), 'phase8 run'];
  if (id === 'teal') expected.push('tl check main.tl');
  if (id === 'fennel') expected.push('phase8 editor', 'fennel-ls --lint main.fnl');
  if (id === 'luau') expected.push('phase8 editor', 'luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau');
  assert.deepEqual(commands(guide), expected, `${id}: wrong starter commands or order`);
  const entry = entries[id];
  assert(example(id, 'phase8.config.lua').includes(`"${entry}"`), `${id}: wrong entry path`);
  assert(tags(guide, 'code').some(el => text(el) === entry), `${id}: missing editable file`);
  const source = example(id, entry);
  const code = id === 'pico8' ? source.split('__lua__\n')[1] : source;
  assert(tags(ball.ids.get(id), 'pre').some(pre => text(pre) === code), `${id}: displayed source differs from ${entry}`);
  if (id !== 'pico8') checkBookmark(`guide-${id}.html`, '#project-file', `languages.html#guide-${id}-project-file`);
}
const runCommands = tags(section('languages.html', 'run'), 'pre').flatMap(pre => text(pre).split('\n'));
for (const command of ['phase8 run', 'phase8 dev', 'phase8 build']) assert(runCommands.includes(command), `language setups: missing ${command}`);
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
const ballMain = single(tags(ball.root, 'main'), 'ball.html content');
assert.deepEqual(ballMain.children.filter(el => el.name === 'section').map(el => el.attrs.id), ['pico8', ...languages], 'ball.html: show all examples in reading order');
for (const id of ['pico8', ...languages]) {
  const panel = ball.ids.get(id);
  assert(panel, `ball.html: missing ${id} panel`);
  if (id === 'pico8') {
    checkCounts(id, text(single(tags(panel, 'p').filter(p => text(p).startsWith('Native cartridge:')), 'native token counts')));
    continue;
  }
  const preview = single(tags(panel, 'details').filter(el => tags(el, 'summary').some(s => text(s).includes('game.pico.lua'))), `${id} compiled preview`);
  checkFold(preview);
  const label = text(single(tags(preview, 'summary'), `${id} preview label`));
  checkCounts(id, label);
  const pre = single(tags(preview, 'pre'), `${id} compiled code block`);
  const output = text(single(tags(pre, 'code'), `${id} compiled code`));
  assert(output.length, `${id}: empty compiled preview`);
  if (previews) assert.equal(output, read(path.join(previews, `${id}.lua`)), `${id}: compiled preview differs from compiler output`);
}
const index = docs.get('index.html');
if (previews) {
  const snippets = tags(index.root, 'pre').flatMap(pre => tags(pre, 'code').map(text));
  for (const file of [new URL('../site/snippets/floor.lua', import.meta.url), path.join(previews, 'floor.pico.lua')]) {
    const expected = read(file);
    assert(snippets.includes(expected), `index.html: missing verbatim ${file} snippet`);
  }
}
const highlighted = (node, kind) => tags(node, 'span').filter(span => span.attrs.class === kind).map(text);
assert(highlighted(ball.ids.get('fennel'), 'kw').includes('fn'));
assert(highlighted(ball.ids.get('typescript'), 'type').includes('number'));
assert.deepEqual(highlighted(section('languages.html', 'guide-typescript'), 'cmd'), ['phase8', 'npm', 'phase8']);

// Check the rendered layout and keyboard controls when Chrome is installed.
// Set CHROME_BIN to require a particular browser on CI or locally.
const chrome = process.env.CHROME_BIN || ['google-chrome', 'chromium', 'chromium-browser',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(bin => spawnSync(bin, ['--version']).status === 0);
if (chrome) {
  const dir = mkdtempSync(path.join(tmpdir(), 'phase8-site-'));
  try {
    const html = read(path.join(site, 'package.html'));
    const base = pathToFileURL(path.resolve(site) + path.sep).href;
    const test = `<script>
      let copied;
      Object.defineProperty(navigator, 'clipboard', {value: {writeText: s => {copied = s}}});
      addEventListener('load', async () => {
        const q = s => document.querySelector(s), visible = el => el.checkVisibility();
        const check = (ok, msg) => { if (!ok) throw Error(msg) };
        try {
          const mobile = matchMedia('(max-width: 45rem)').matches;
          check(visible(q('aside nav')) !== mobile && visible(q('.mobile-nav')) === mobile, 'responsive menus');
          if (mobile) q('.mobile-nav summary').click();
          const nav = q(mobile ? '.mobile-nav nav' : 'aside nav');
          check(visible(nav) && nav.querySelector('ul ul a').getBoundingClientRect().left > nav.querySelector('[aria-current]').getBoundingClientRect().left, 'indented outline');
          const fold = q('.file-fold'), code = fold.querySelector('pre code');
          check(visible(fold.querySelector('.show-code')) && !visible(fold.querySelector('.hide-code')), 'closed label');
          fold.querySelector('summary').click();
          check(!visible(fold.querySelector('.show-code')) && visible(fold.querySelector('.hide-code')) && visible(code), 'open label');
          for (const token of [code.querySelector('.kw'), q('pre .cmd')]) check(getComputedStyle(token).color !== getComputedStyle(token.parentElement).color, 'colored token');
          const button = fold.querySelector('button');
          button.scrollIntoView();
          const rect = () => JSON.stringify(code.getBoundingClientRect());
          button.hidden = true;
          const before = rect();
          button.hidden = false;
          button.focus({preventScroll:true});
          check(getComputedStyle(button).opacity === '1' && button.getAttribute('aria-label') === 'Copy code', 'keyboard copy control');
          button.click(); await Promise.resolve();
          check(copied === code.textContent && before === rect() && button.textContent === 'Copied', 'copy without shifting');
          document.body.textContent = 'PASS '+(mobile ? 'mobile' : 'desktop');
        } catch (err) { document.body.textContent = 'FAIL '+err; }
      });
    </script>`;
    const file = path.join(dir, 'test.html');
    writeFileSync(file, html.replace('<head>', `<head><base href="${base}">`).replace('</body>', test + '</body>'));
    for (const [width, mode] of [[1280, 'desktop'], [480, 'mobile']]) {
      const output = execFileSync(chrome, ['--headless', ...(process.getuid?.() === 0 ? ['--no-sandbox'] : []), '--disable-gpu', '--disable-background-networking',
        `--user-data-dir=${dir}/profile`, `--window-size=${width},900`, '--dump-dom', pathToFileURL(file).href],
        {encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 30000});
      assert(output.includes(`<body>PASS ${mode}</body>`), output.match(/<body>FAIL [^<]*/)?.[0] ?? `${mode}: browser check did not finish`);
    }
  } finally { rmSync(dir, {recursive:true, force:true}); }
} else console.warn('Chrome not found; skipped responsive layout and clipboard checks (set CHROME_BIN to enable).');
console.log(`Verified ${docs.size} documents and seven compiled previews${previews ? ' against build artifacts' : ' (pass preview-directory for exact comparison)'}.`);
