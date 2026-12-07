-- Generate static guides from the same starter files used in the cart tests.
local before_path, after_path, out = assert(arg[1]), assert(arg[2]), assert(arg[3])
local guides = {
  {name='Fennel', dir='fennel', file='main.fnl', compile='fennel --compile main.fnl > main.lua',
   intro='Fennel is a Lisp that compiles to Lua. Declare each console hook with <code>global</code> so PICO-8 can call it.'},
  {name='Teal', dir='teal', file='main.tl', compile='tl gen --gen-target 5.3 --gen-compat off main.tl',
   intro='Teal is typed Lua. In this example the frame counter is an <code>integer</code>. Teal checks the type and removes the annotation when it writes Lua.'},
  {name='MoonScript', dir='moonscript', file='main.moon', compile='moonc -p main.moon > main.lua',
   intro='MoonScript uses indentation for function bodies. Use <code>export</code> on the three hooks so they are global in the generated Lua.'},
}
local function escape(s)
  return (s:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end
local words = {integer='type', number='type'}
for word in ('function local end fn global var set export'):gmatch('%S+') do words[word] = 'kw' end
local function sample(dir, file)
  local f = assert(io.open('examples/' .. dir .. '/' .. file))
  local s = assert(f:read('a')):gsub('%s+$', '')
  f:close()
  s = escape(s):gsub('[%w_]+', function(w)
    return words[w] and ('<span class="' .. words[w] .. '">' .. w .. '</span>') or w
  end)
  return '<figure><figcaption>' .. file .. '</figcaption><pre><code>' .. s .. '</code></pre></figure>'
end
local function shell(s)
  s = ('\n' .. escape(s)):gsub('\n([%w_.]+)', '\n<span class="cmd">%1</span>'):sub(2)
  return '<pre><code>' .. s .. '</code></pre>'
end
local function counts(path)
  local result = {}
  for line in io.lines(path) do
    local key, n, limit = line:match('^count:None:(%w+):(%d+):(%d+)$')
    if key then result[key] = {n, limit} end
  end
  return result
end
local before, after = counts(before_path), counts(after_path)
local rows = {}
for _, metric in ipairs({{'tokens', 'Tokens'}, {'chars', 'Code characters'}, {'compressed', 'Compressed code (bytes)'}}) do
  local a, b = assert(before[metric[1]]), assert(after[metric[1]])
  assert(a[2] == b[2], 'inconsistent shrinko8 limits')
  rows[#rows + 1] = ('<tr><th scope="row">%s</th><td>%s</td><td>%s</td><td>%s</td></tr>'):format(metric[2], a[1], b[1], b[2])
end
local function page(file, title, body)
  local f = assert(io.open(out .. '/' .. file .. '.html', 'w'))
  local nav = {}
  for _, link in ipairs({{'index','Lua'}, {'fennel','Fennel'}, {'teal','Teal'}, {'moonscript','MoonScript'}}) do
    nav[#nav + 1] = ('<a href="%s.html"%s>%s</a>'):format(link[1], link[1] == file and ' aria-current="page"' or '', link[2])
  end
  assert(f:write([[<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>]], title, [[ · phase8</title><link rel="icon" href="lua_pico_8.png"><link rel="stylesheet" href="style.css"></head><body>
<header><a class="brand" href="index.html"><img src="phase8-lockup.png" width="264" height="90" alt="phase8"></a><a href="https://github.com/h0rv/phase8">GitHub</a></header>
<nav aria-label="Language guides">]], table.concat(nav, ' '), [[</nav><main><h1>]], title, '</h1>', body, '</main></body></html>\n'))
  assert(f:close())
end
local hooks = [[<p>PICO-8 calls <code>_init</code> once at startup, <code>_update</code> 30 times per second and <code>_draw</code> to render a frame. This counter prints whole seconds and starts over after a minute.</p>]]
page('index', 'Lua for PICO-8', [[
<p class="lead">Write a game in standard Lua. Phase8 compiles it to the Lua that runs on PICO-8.</p>
<p>You can also start with a language that compiles to Lua. Its compiler runs first, then phase8. See the guides above for a typed Lua example in Teal and the same program in Fennel and MoonScript.</p>
<h2>Install the CLI</h2><p>From the phase8 checkout, run LuaRocks with Lua 5.4 or 5.5:</p>]] .. shell('luarocks make phase8-scm-1.rockspec') .. [[
<h2>A one-file game</h2>]] .. hooks .. '<p>Save this as <code>main.lua</code>. It uses only standard Lua functions.</p>' .. sample('lua','main.lua') .. [[
<p>Compile it from the directory containing that file:</p>]] .. shell('phase8 main.lua -o game.pico.lua') .. [[
<p>The result is Lua source. For example, phase8 changes <code>math.floor</code> to PICO-8’s <code>flr</code>.</p>
<h2 id="package">Make a cartridge</h2><p>A <code>.p8</code> file is a cartridge you can open in PICO-8. To make one, run <a href="https://github.com/thisismypassport/shrinko8">shrinko8</a> separately on the generated Lua:</p>]] .. shell('shrinko8.py game.pico.lua clock.p8 --lint --minify-safe-only --input-count --count') .. [[
<p>Open the resulting <code>clock.p8</code> in PICO-8. Phase8 itself does not minify the code. Here is the difference shrinko8 makes for this example:</p>
<table><caption>Clock example, measured at build time</caption><thead><tr><th scope="col">Code size</th><th scope="col">Before minifying</th><th scope="col">After</th><th scope="col">Cart limit</th></tr></thead><tbody>]] .. table.concat(rows) .. [[</tbody></table>
<p>Tokens count language elements, not bytes. Shorter names can save characters without saving a token.</p>
<details><summary>Using more than one Lua file</summary><p>For this directory layout:</p><pre><code>main.lua
game/
  physics.lua</code></pre><p>Import the module in <code>main.lua</code>:</p><pre><code><span class="kw">local</span> physics = require("game.physics")</code></pre><p>The module is included when phase8 compiles the entry file. To look for modules in another directory too:</p>]] .. shell('phase8 main.lua --path vendor -o game.pico.lua') .. [[<p>Libraries that need native code or file I/O won’t run on the console. See the <a href="https://github.com/h0rv/phase8/blob/main/docs/compatibility.md">compatibility notes</a>.</p></details>]])
for _, g in ipairs(guides) do
  page(g.dir, g.name .. ' for PICO-8', '<p class="lead">' .. g.intro .. '</p><h2>Starter code</h2>' .. hooks .. '<p>Save this as <code>' .. g.file .. '</code>:</p>' .. sample(g.dir, g.file) ..
    '<h2>Build and run</h2><p>With ' .. g.name .. ', <a href="index.html">phase8</a> and shrinko8 installed, run these commands in the same directory:</p>' ..
    shell(g.compile .. '\nphase8 main.lua -o game.pico.lua\nshrinko8.py game.pico.lua clock.p8 --lint --minify-safe-only') ..
    '<p>The first command writes standard Lua. The second translates it to PICO-8 Lua. The third packages it as <code>clock.p8</code>. Open that cartridge in PICO-8 to see the counter.</p>')
end
