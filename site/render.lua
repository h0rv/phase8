-- Build static pages from the source files that the replay suite runs.
local before_path, after_path, out = assert(arg[1]), assert(arg[2]), assert(arg[3])
local guides = {
  {'lua','Lua','main.lua',nil,'Use ordinary Lua for the game logic. PICO-8 provides the drawing functions. No language compiler is needed before phase8.'},
  {'teal','Teal','main.tl','tl gen --gen-target 5.3 --gen-compat off main.tl', 'Teal is typed Lua. Declare the console functions and give the position and speed integer types. Teal checks those types before writing Lua.'},
  {'fennel','Fennel','main.fnl','fennel --compile main.fnl > main.lua', 'Use <code>var</code> for the two values that change. Declare the three hooks with <code>global</code> so PICO-8 can call them.'},
  {'moonscript','MoonScript','main.moon','moonc -p main.moon > main.lua','Use <code>export</code> for the three hooks. Without it, MoonScript makes the functions local and PICO-8 cannot call them.'},
  {'yuescript','YueScript','main.yue','yue --target 5.1 -o main.lua main.yue','Declare the hooks with <code>global</code>. The <code>yue</code> compiler writes Lua 5.1 source; phase8 takes that source as input.'},
  {'typescript','TypeScript','main.ts','npm ci\nnpx --no-install tstl -p tsconfig.json', 'Use <a href="https://typescripttolua.github.io/">TypeScriptToLua</a>, not the JavaScript output of <code>tsc</code>. The <a href="https://github.com/h0rv/phase8/tree/main/examples/typescript">example directory</a> includes the compiler settings, locked npm dependencies and declarations for the two drawing functions. Keep the hooks in a script without imports or exports so the generated functions are global.'},
  {'luau','Luau','main.luau','darklua process --config darklua.json main.luau main.lua','Write the game logic in Luau, but call the PICO-8 drawing API instead of Roblox services. For this example, <a href="https://darklua.com/">darklua</a> removes type annotations and lowers compound assignments. The two rules are in <a href="https://github.com/h0rv/phase8/blob/main/examples/luau/darklua.json">darklua.json</a>. This does not port the Roblox engine, its objects or its libraries.'},
}
local function escape(s)
  return (s:gsub('&','&amp;'):gsub('<','&lt;'):gsub('>','&gt;'))
end
local keywords = {integer='type',number='type',void='type'}
for w in ('function local end fn global var set export if when or then let'):gmatch('%S+') do keywords[w] = 'kw' end
local function code(s)
  return '<pre><code>' .. s .. '</code></pre>'
end
local function source(s)
  return code((escape(s):gsub('[%w_]+', function(w)
    return keywords[w] and ('<span class="' .. keywords[w] .. '">' .. w .. '</span>') or w
  end)))
end
local function shell(s)
  return code(('\n' .. escape(s)):gsub('\n([%w_.]+)', '\n<span class="cmd">%1</span>'):sub(2))
end
local function read(path)
  local f = assert(io.open(path)); local s = assert(f:read('a')); f:close()
  return (s:gsub('%s+$',''))
end
local function counts(path)
  local result = {}
  for line in io.lines(path) do
    local key,n,limit = line:match('^count:None:(%w+):(%d+):(%d+)$')
    if key then result[key] = {n,limit} end
  end
  return result
end
local function size_table()
  local before, after, rows = counts(before_path), counts(after_path), {}
  for _, metric in ipairs({{'tokens','Tokens'},{'chars','Code characters'},{'compressed','Compressed code (bytes)'}}) do
    local a, b = assert(before[metric[1]]), assert(after[metric[1]])
    assert(a[2] == b[2]); rows[#rows+1] = ('<tr><th scope="row">%s</th><td>%s</td><td>%s</td><td>%s</td></tr>'):format(metric[2],a[1],b[1],b[2])
  end
  return '<table><caption>Lua bouncing ball, measured at build time</caption><thead><tr><th scope="col">Code size</th><th scope="col">Before minifying</th><th scope="col">After</th><th scope="col">Cart limit</th></tr></thead><tbody>' .. table.concat(rows) .. '</tbody></table>'
end
local topics = {{'index','Get started'},{'tools','Build the examples'},{'modules','Import modules'},{'package','Package a cartridge'},{'compatibility','Runtime limits'}}
local function navigation(current)
  local function group(label, links)
    local items = {}
    for _, link in ipairs(links) do
      items[#items+1] = ('<li><a href="%s.html"%s>%s</a></li>'):format(link[1],link[1]==current and ' aria-current="page"' or '',link[2])
    end
    return '<p>' .. label .. '</p><ul>' .. table.concat(items) .. '</ul>'
  end
  return '<nav aria-label="Documentation">' .. group('Guide',topics) .. group('Reference cartridge',{{'pico8','PICO-8 Lua'}}) .. group('Language examples',guides) .. '</nav>'
end
local function page(file,title,body)
  local f = assert(io.open(out .. '/' .. file .. '.html','w')); local nav = navigation(file)
  assert(f:write([[<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>]], title, [[ · phase8</title><link rel="icon" href="lua_pico_8.png"><link rel="stylesheet" href="style.css"></head><body>
<a class="skip" href="#content">Skip to content</a><header><a href="index.html"><img src="phase8-lockup.png" width="264" height="90" alt="phase8"></a><a href="https://github.com/h0rv/phase8">GitHub</a></header>
<div class="layout"><aside>]],nav,[[</aside><details class="mobile-nav"><summary>Documentation menu</summary>]],nav,[[</details><main id="content"><h1>]],title,'</h1>',body,'</main></div></body></html>\n')); assert(f:close())
end
page('index','Lua for PICO-8', [[<p class="lead">Write your game in standard Lua. Phase8 translates it to PICO-8 Lua.</p>
<p>You can also write the game in a language that compiles to Lua. Run that language’s compiler first, then pass its output to phase8.</p>
<h2>Install phase8</h2><p>With Git and LuaRocks for Lua 5.4 or 5.5 installed, run this from any directory:</p>]] .. shell('luarocks install https://raw.githubusercontent.com/h0rv/phase8/main/phase8-scm-1.rockspec') .. [[
<h2>Compile a file</h2><p>Save this code as <code>main.lua</code>. It uses the Lua standard library to round a number down.</p>]] .. source('function _draw()\n  print(math.floor(3.75))\nend') .. [[<p>In the same directory, run:</p>]] .. shell('phase8 main.lua -o game.pico.lua') .. [[<p>Open <code>game.pico.lua</code>. The call to <code>math.floor</code> is now a call to <code>flr</code>, the PICO-8 equivalent. Phase8 writes source code, not a cartridge.</p>
<p>To run this code on the console, <a href="package.html">package a cartridge</a>. For a program with motion and graphics, start with the <a href="lua.html">Lua bouncing ball</a> or choose another language from the menu.</p>]])
page('tools','Build the examples', [[<p>Each language example draws the same ball. Use the repository’s build task to try one without installing the frontend compilers separately.</p>
<h2>Install the tools</h2><p>Install <a href="https://mise.jdx.dev/">mise</a>, Git, make and your system’s C/C++ build tools. From the phase8 checkout, run:</p>]] .. shell('mise trust\nmise install') .. [[<h2>Run an example</h2><p>For example, to compile the <a href="teal.html">Teal starter</a> and package its output, run:</p>]] .. shell('mise run cart examples/teal/main.tl ball.p8') .. [[<p>Open <code>ball.p8</code> in PICO-8. A yellow ball travels across a dark blue screen. Each language page gives the corresponding command and shows how to run the compilers separately.</p>
<h2>Check the rendered frames</h2><p>Run <code>mise run fake08</code> to build the headless FAKE-08 emulator and replay the cartridges. The test checks the rendered ball as it moves in both directions. The first run needs network access.</p>
<p>The <a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual, section 1.2</a>, has a Hello World program and a circle you move with the arrow keys. The examples here are an original automatic bounce, not copies of a bundled demo cart.</p>]])
page('modules','Import modules', [[<p>Split your game into Lua files and import each module by name. Start with this directory layout:</p>]] .. code('main.lua\ngame/\n  physics.lua') .. [[<p>In <code>main.lua</code>, import the module:</p>]] .. source('local physics = require("game.physics")') .. [[<p>When you compile <code>main.lua</code>, phase8 looks for <code>game/physics.lua</code>, then <code>game/physics/init.lua</code>. It includes each module once. Imports must use string literals; dynamic or circular imports are errors.</p>
<h2>Add a search directory</h2><p>If modules live under <code>vendor/</code>, add that directory after the entry directory in the search order:</p>]] .. shell('phase8 main.lua --path vendor -o game.pico.lua') .. [[<p>Repeat <code>--path</code> for additional directories. Phase8 does not install dependencies or supply native libraries.</p>]])
page('package','Package a cartridge', [[<p>A <code>.p8</code> cartridge is a file you can open in PICO-8. Use <a href="https://github.com/thisismypassport/shrinko8">shrinko8</a> to package your compiled Lua. Phase8 and shrinko8 are independent tools.</p>
<h2>Build the cartridge</h2><p>Start with the <code>game.pico.lua</code> you produced with phase8. Run:</p>]] .. shell('shrinko8.py game.pico.lua game.p8 --lint --minify-safe-only --input-count --count') .. [[<p>This checks the code, minifies it and writes <code>game.p8</code>. Open that file in PICO-8.</p>
<h2>Read the size report</h2><p>The input counts describe the bundled Lua before minification. The output counts describe the code in the cartridge. Here are the results for the <a href="lua.html">Lua example</a>:</p>]] .. size_table() .. [[<p>Tokens count language elements, not bytes. Shortening a variable name saves characters without saving a token. Compressed size measures the code, not the entire cartridge file.</p>]])
page('compatibility','Runtime limits', [[<p>Translating a program does not change the console’s number format, memory budget or available APIs.</p>
<h2>Numbers</h2><p>PICO-8 uses signed 16.16 fixed point numbers. Adding one to 32767 wraps to −32768. A right shift of one by one bit gives 0.5, not the integer zero. Use floor division when you need an integer quotient.</p>
<h2>Libraries</h2><p>Use libraries whose source and dependencies can run on the console. Desktop file I/O, native modules, JavaScript built-ins and Roblox engine services do not become available when you translate the source.</p>
<h2>Memory</h2><p>Bundling keeps module locals in separate scopes, but each module still costs one outer local. Passing the token check does not guarantee that a cart fits the runtime’s local or heap limits.</p>
<p>See the <a href="https://github.com/h0rv/phase8/blob/main/docs/compatibility.md">tested corner cases</a> and the <a href="https://github.com/h0rv/phase8/blob/main/docs/SPEC.md">compiler reference</a> for individual rewrites and diagnostics.</p>]])
local native = assert(read('examples/pico8/ball.p8'):match('\n__lua__\n(.+)$'))
page('pico8','PICO-8 Lua: bouncing ball', [[<p class="lead">This is the same bouncing ball written directly in PICO-8 Lua. It runs without phase8 or a frontend compiler.</p>]] .. source(native) .. [[<p>Compare <code>x+=dx</code> with <code>x = x + dx</code> in the <a href="lua.html">standard Lua example</a>. Both move the ball two pixels per update and reverse its direction at the same positions.</p><h2>Run it</h2><p>Paste the program into the PICO-8 code editor. Press Ctrl+R to run it. You can also open the <a href="https://github.com/h0rv/phase8/blob/main/examples/pico8/ball.p8">complete cartridge</a> in PICO-8.</p>]])
for _, g in ipairs(guides) do
  local dir,name,file,compile,intro = table.unpack(g)
  local path = 'examples/' .. dir .. '/' .. file
  local start = '<p class="lead">Draw a yellow ball and bounce it between the sides of the screen.</p><p>' .. intro .. '</p>'
  local body = '<h2>Read the program</h2><p><code>_init</code> sets the starting position and speed. At each update, the ball moves two pixels. It reverses direction at x = 8 or x = 120. On each draw, clear the previous frame and draw a filled circle at the new position.</p><figure><figcaption>' .. file .. '</figcaption>' .. source(read(path)) .. '</figure>'
  local build = '<h2>Run it</h2><p>After you <a href="tools.html">install the example tools</a>, run this command from the repository root:</p>' .. shell('mise run cart ' .. path .. ' ball.p8') .. '<p>Open <code>ball.p8</code> in PICO-8. The ball starts on the left and bounces without any input. Change the speed from 2 to 4 and rebuild to make it move faster.</p>'
  local manual = '<details><summary>Build without the cart task</summary><p>With the tools on your path, run these commands from <code>examples/' .. dir .. '/</code>:</p>' .. shell((compile and compile .. '\n' or '') .. 'phase8 main.lua -o game.pico.lua\nshrinko8.py game.pico.lua ball.p8 --lint --minify-safe-only') .. '</details>'
  page(dir,name .. ': bouncing ball',start .. body .. '<p>Compare this with the <a href="pico8.html">native PICO-8 Lua version</a>.</p>' .. build .. manual)
end
