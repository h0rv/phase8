-- Color the words used in the example at build time. No client-side highlighter.
local function escape(s)
  return (s:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end
local function highlight(s, words)
  return (escape(s):gsub('[%w_]+', function(word)
    local color = words[word]
    return color and ('<span class="' .. color .. '">' .. word .. '</span>') or word
  end))
end
local f = assert(io.open('tests/fixtures/teal/bounce.tl', 'r'))
local teal = assert(f:read('a')):gsub('%s+$', '')
f:close()
local tokens = {number = 'type'}
for word in ('return function local if or then end'):gmatch('%S+') do tokens[word] = 'kw' end
local function shell(s)
  return ('\n' .. escape(s)):gsub('\n([%w_.]+)', '\n<span class="cmd">%1</span>'):sub(2)
end

-- shrinko8's machine-readable counts: count:None:metric:value:limit.
local function counts(path)
  local result = {}
  for line in io.lines(path) do
    local key, n, limit = line:match('^count:None:(%w+):(%d+):(%d+)$')
    if key then result[key] = {n, limit} end
  end
  return result
end
local before, after = counts(assert(arg[1])), counts(assert(arg[2]))
local rows = {}
for _, metric in ipairs({{'tokens', 'Tokens'}, {'chars', 'Code characters'}, {'compressed', 'Compressed code (bytes)'}}) do
  local a, b = assert(before[metric[1]]), assert(after[metric[1]])
  assert(a[2] == b[2], 'inconsistent shrinko8 limits')
  rows[#rows + 1] = ('<tr><th scope="row">%s</th><td>%s</td><td>%s</td><td>%s</td></tr>'):format(metric[2], a[1], b[1], b[2])
end

io.write([[<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="description" content="Translate standard Lua to PICO-8 Lua and bundle local modules.">
<title>phase8 · Lua for PICO-8</title>
<link rel="icon" href="lua_pico_8.png"><link rel="stylesheet" href="style.css">
</head>
<body>
<header><a class="brand" href="#top"><img src="phase8-lockup.png" width="264" height="90" alt="phase8"></a><a href="https://github.com/h0rv/phase8">GitHub</a></header>
<main id="top">
<h1>Lua for PICO-8</h1>
<p class="lead">Phase8 takes standard Lua as input and writes PICO-8 Lua. It bundles local <code>require</code> imports into the output file.</p>
<ol class="flow" aria-label="Build stages"><li><small>Input</small>Standard Lua</li><li><small>phase8</small>PICO-8 Lua</li><li><small>shrinko8 (optional)</small>.p8 cartridge</li></ol>
<p>The input can be handwritten or generated. For example, you can type-check a game with <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/teal">Teal</a>, then pass its Lua output to phase8. The <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/fennel">Fennel</a> and <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/moon">MoonScript</a> examples work the same way.</p>

<section><h2>Install and run</h2>
<p>Download the <a href="phase8-scm-1.all.rock" download>LuaRocks package</a> for Lua 5.4 or 5.5. Install it, then compile your entry file:</p>
<pre><code>]], shell([[luarocks install ./phase8-scm-1.all.rock
phase8 main.lua -o game.pico.lua]]), [[</code></pre>
<p>Start with the file that defines your console hooks. Phase8 resolves <code>require("game.physics")</code> to <code>game/physics.lua</code> or <code>game/physics/init.lua</code> relative to that file. Add another module directory with <code>--path DIR</code>.</p>
</section>
<section><h2>Example: compiling from Teal</h2>
<p>This movement function uses Teal’s type annotations. Teal checks the types; phase8 only sees the generated Lua.</p>
<figure><figcaption>bounce.tl</figcaption><pre><code>]], highlight(teal, tokens), [[</code></pre></figure>
<p>From the <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/teal">example directory</a>, generate both modules before bundling the entry file:</p>
<pre><code>]], shell([[tl gen --gen-target 5.3 --gen-compat off bounce.tl
tl gen --gen-target 5.3 --gen-compat off main.tl
phase8 main.lua -o game.pico.lua]]), [[</code></pre>
</section>
<section><h2>Count tokens and package a cart</h2>
<p>Phase8 does not minify or package code. Run <a href="https://github.com/thisismypassport/shrinko8">shrinko8</a> separately to do either. Here’s the packaging step for Beacon Run, using the <a href="beacon.lua" download>Lua output</a> from phase8:</p>
<pre><code>]], shell([[shrinko8.py beacon.lua beacon.p8 --lint \
  --minify-safe-only --input-count --count]]), [[</code></pre>
<table><caption><a href="beacon.p8" download>Beacon Run</a>, measured at build time</caption><thead><tr><th scope="col">Code size</th><th scope="col">Before minifying</th><th scope="col">After</th><th scope="col">Cart limit</th></tr></thead><tbody>]], table.concat(rows), [[</tbody></table>
<p>Tokens count language elements, not bytes. Shorter variable names can save characters without saving a token. The compressed size here measures code, not the whole <code>.p8</code> file.</p>
</section>
<section><h2>Can I use a Lua library?</h2>
<p>Yes, if its source and dependencies use features available on PICO-8. Phase8 bundles static imports; it does not install packages or supply desktop APIs. Libraries that need native modules or file I/O won’t work. Check the <a href="https://github.com/h0rv/phase8/blob/main/docs/compatibility.md">compatibility notes</a> for runtime differences.</p>
</section>
</main><footer><a href="phase8.lua" download>Download the standalone compiler</a> (Lua 5.4 or 5.5)</footer>
</body></html>
]])
