-- Build static pages from the source files that the replay suite runs.
local before_path, after_path, out = assert(arg[1]), assert(arg[2]), assert(arg[3])
local guides = {
  {'lua','Lua','main.lua',nil,'Use ordinary Lua for the game logic. PICO-8 provides the drawing functions. No language compiler is needed before phase8.'},
  {'teal','Teal','main.tl','tl gen --gen-target 5.3 --gen-compat off main.tl', 'Teal is typed Lua. Declare the console functions and give the position and speed integer types. Teal checks those types before writing Lua.'},
  {'fennel','Fennel','main.fnl','fennel --compile main.fnl > main.lua', 'Use <code>var</code> for the two values that change. Declare the three hooks with <code>global</code> so PICO-8 can call them.'},
  {'moonscript','MoonScript','main.moon','moonc -p main.moon > main.lua','Use <code>export</code> for the three hooks. Without it, MoonScript makes the functions local and PICO-8 cannot call them.'},
  {'yuescript','YueScript','main.yue','yue --target 5.1 -o main.lua main.yue','Declare the hooks with <code>global</code>. The <code>yue</code> compiler writes Lua 5.1 source; phase8 takes that source as input.'},
  {'typescript','TypeScript','main.ts','npx --no-install tstl -p tsconfig.json', 'Use <a href="https://typescripttolua.github.io/">TypeScriptToLua</a> to compile the game. Keep the hooks in a script without imports or exports so the generated functions are global.'},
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
-- Highlight valid JSON without reformatting it. Scan strings before literals.
local function json(s)
  local parts, i = {}, 1
  while i <= #s do
    local stop, class = i, nil
    if s:sub(i,i) == '"' then
      stop = i + 1
      while stop <= #s and s:sub(stop,stop) ~= '"' do
        stop = stop + (s:sub(stop,stop) == '\\' and 2 or 1)
      end
      class = s:match('^%s*:',stop+1) and 'json-key' or 'json-string'
    else
      local token = s:match('^[%a%d+%.%-]+',i)
      if token then stop, class = i+#token-1, 'json-literal' end
    end
    local text = escape(s:sub(i,stop))
    parts[#parts+1] = class and ('<span class="' .. class .. '">' .. text .. '</span>') or text
    i = stop + 1
  end
  return code(table.concat(parts))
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
local topics = {{'index','Get started'},{'tools','Run a game'},{'modules','Import modules'},{'package','Package a cartridge'},{'compatibility','Runtime limits'}}
local function navigation(current)
  local function group(label, links)
    local items = {}
    for _, link in ipairs(links) do
      items[#items+1] = ('<li><a href="%s.html"%s>%s</a></li>'):format(link[1],link[1]==current and ' aria-current="page"' or '',link[2])
    end
    return '<p>' .. label .. '</p><ul>' .. table.concat(items) .. '</ul>'
  end
  return '<nav aria-label="Documentation">' .. group('Guide',topics) .. group('Example',{{'ball','Bouncing ball'}}) .. '</nav>'
end
local function page(file,title,body)
  local f = assert(io.open(out .. '/' .. file .. '.html','w')); local nav = navigation(file)
  assert(f:write([[<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>]], title, [[ · phase8</title><link rel="icon" href="lua_pico_8.png"><link rel="stylesheet" href="style.css"><script defer src="copy.js"></script></head><body>
<a class="skip" href="#content">Skip to content</a><header><a href="index.html"><img src="phase8-lockup.png" width="264" height="90" alt="phase8"></a><a href="https://github.com/h0rv/phase8">GitHub</a></header>
<div class="layout"><aside>]],nav,[[</aside><details class="mobile-nav"><summary>Documentation menu</summary>]],nav,[[</details><main id="content"><h1>]],title,'</h1>',body,'</main></div></body></html>\n')); assert(f:close())
end
page('index','Lua for PICO-8', [[<p class="lead">Write your game in standard Lua. Phase8 translates it to PICO-8 Lua.</p>
<p>You can also write the game in a language that compiles to Lua. Run that language’s compiler first, then pass its output to phase8.</p>
<h2>Install phase8</h2><p>With Git and LuaRocks for Lua 5.4 or 5.5 installed, run this from any directory:</p>]] .. shell('luarocks install https://raw.githubusercontent.com/h0rv/phase8/main/phase8-scm-1.rockspec') .. [[
<h2>Compile a file</h2><p>Save this code as <code>main.lua</code>. It uses the Lua standard library to round a number down.</p>]] .. source('function _draw()\n  print(math.floor(3.75))\nend') .. [[<p>In the same directory, run:</p>]] .. shell('phase8 main.lua -o game.pico.lua') .. [[<p>Open <code>game.pico.lua</code>. The call to <code>math.floor</code> is now a call to <code>flr</code>, the PICO-8 equivalent. Phase8 writes source code, not a cartridge.</p>
<p>To run this code on the console, <a href="package.html">package a cartridge</a>. For a program with motion and graphics, try the <a href="ball.html">bouncing ball example</a> and switch between languages.</p>]])
page('tools','Run a game', [[<p>Write code in your editor and use a player to try it. You do not need the PICO-8 editor or a phase8 checkout.</p><h2>Choose a player</h2><p><a href="index.html">Install phase8</a>. Install <a href="https://www.lexaloffle.com/pico-8.php">PICO-8 (paid)</a> or the <a href="https://github.com/jtothebell/fake-08">FAKE-08 desktop emulator</a>. The runner uses Bash and looks for <code>pico8</code> first, then <code>FAKE08</code> on your PATH. If your player is elsewhere, set <code>PICO8</code> or <code>FAKE08</code> to its executable path.</p><p>To use another player, set <code>PHASE8_PLAYER</code> to an executable that accepts a <code>.p8</code> cartridge path as its only argument. This overrides both defaults. If your player needs flags, point it to a wrapper script.</p><h2>Edit, run and repeat</h2><p>Copy the <a href="ball.html#lua">Lua ball example</a> into <code>main.lua</code> in a new folder. Open a terminal in that folder and run:</p>]] .. shell('phase8 run main.lua') .. [[<p>Close the player. In your editor, change the starting speed from 2 to 4 and save. Run the same command again. The ball should now move twice as fast.</p><p>Each run rebuilds a temporary cartridge from your saved files. It does not watch for changes or minify code. For Teal, install Teal and run <code>phase8 run main.tl</code> instead. To keep a cartridge, see <a href="package.html">Package a cartridge</a>.</p><p>FAKE-08 is an emulator. Check your final game in PICO-8 if that is where you plan to release it.</p>]])
page('modules','Import modules', [[<p>Split your game into Lua files and import each module by name. Start with this directory layout:</p>]] .. code('main.lua\ngame/\n  physics.lua') .. [[<p>In <code>main.lua</code>, import the module:</p>]] .. source('local physics = require("game.physics")') .. [[<p>When you compile <code>main.lua</code>, phase8 looks for <code>game/physics.lua</code>, then <code>game/physics/init.lua</code>. It includes each module once. Imports must use string literals; dynamic or circular imports are errors.</p>
<h2>Add a search directory</h2><p>If modules live under <code>vendor/</code>, add that directory after the entry directory in the search order:</p>]] .. shell('phase8 main.lua --path vendor -o game.pico.lua') .. [[<p>Repeat <code>--path</code> for additional directories. Phase8 does not install dependencies or supply native libraries.</p>]])
page('package','Package a cartridge', [[<p>A <code>.p8</code> cartridge is a file you can open in PICO-8. Use <a href="https://github.com/thisismypassport/shrinko8">shrinko8</a> to package your compiled Lua. Phase8 and shrinko8 are independent tools.</p>
<h2>Build the cartridge</h2><p>Start with the <code>game.pico.lua</code> you produced with phase8. With <a href="https://docs.astral.sh/uv/getting-started/installation/">uv installed</a>, run:</p>]] .. shell('uv tool run --from shrinko shrinko8 game.pico.lua game.p8 --count') .. [[<p>This writes <code>game.p8</code> and reports its size. Open that file in PICO-8.</p>
<h2>Read the size report</h2><p>Add <code>--lint --minify-safe-only --input-count</code> to check and minify the code. The input counts describe the bundled Lua before minification. The output counts describe the code in the cartridge. Here are the results for the <a href="ball.html#lua">Lua example</a>:</p>]] .. size_table() .. [[<p>Tokens count language elements, not bytes. Shortening a variable name saves characters without saving a token. Compressed size measures the code, not the entire cartridge file.</p>]])
page('compatibility','Runtime limits', [[<p>Translating a program does not change the console’s number format, memory budget or available APIs.</p>
<h2>Numbers</h2><p>PICO-8 uses signed 16.16 fixed point numbers. Adding one to 32767 wraps to −32768. A right shift of one by one bit gives 0.5, not the integer zero. Use floor division when you need an integer quotient.</p>
<h2>Libraries</h2><p>Use libraries whose source and dependencies can run on the console. Desktop file I/O, native modules, JavaScript built-ins and Roblox engine services do not become available when you translate the source.</p>
<h2>Memory</h2><p>Bundling keeps module locals in separate scopes, but each module still costs one outer local. Passing the token check does not guarantee that a cart fits the runtime’s local or heap limits.</p>
<p>See the <a href="https://github.com/h0rv/phase8/blob/main/docs/compatibility.md">tested corner cases</a> and the <a href="https://github.com/h0rv/phase8/blob/main/docs/SPEC.md">compiler reference</a> for individual rewrites and diagnostics.</p>]])
local native = assert(read('examples/pico8/ball.p8'):match('\n__lua__\n(.+)$'))
local websites = {lua='https://www.lua.org/', pico8='https://www.lexaloffle.com/pico-8.php', teal='https://teal-language.org/', fennel='https://fennel-lang.org/', moonscript='https://moonscript.org/', yuescript='https://yuescript.org/', typescript='https://www.typescriptlang.org/', luau='https://luau.org/'}
local choices = {{'pico8','PICO-8 Lua'},table.unpack(guides)}
local function panel(id, name, content)
  local tabs = {}
  for _, choice in ipairs(choices) do
    tabs[#tabs+1] = ('<a href="#%s"%s>%s</a>'):format(choice[1],choice[1]==id and ' aria-current="true"' or '',choice[2])
  end
  local url = 'ball.html#' .. id
  local f = assert(io.open(out .. '/' .. id .. '.html','w'))
  f:write('<!doctype html><html lang="en"><meta charset="utf-8"><title>Bouncing ball</title><meta http-equiv="refresh" content="0;url=' .. url .. '"><a href="' .. url .. '">Bouncing ball in ' .. name .. '</a></html>'); f:close()
  return '<section class="language" id="' .. id .. '"><nav class="choices" aria-label="Choose a language">' .. table.concat(tabs,' ') .. '</nav><h2><a href="' .. websites[id] .. '">' .. name .. '</a></h2>' .. content .. '</section>'
end
local panels = {panel('pico8','PICO-8 Lua','<p>This is the native reference. Paste the code into the PICO-8 editor and press Ctrl+R. No compiler is needed.</p>' .. source(native))}
local tools = {lua='No frontend compiler is needed.',teal='Install Teal (tl).',fennel='Install Fennel (fennel).',moonscript='Install MoonScript (moonc).',yuescript='Install YueScript (yue).',luau='Install darklua.',typescript='Install Node.js and npm.'}
local extras = {typescript={'pico8.d.ts','tsconfig.json','package.json'},luau={'darklua.json'}}
for _, g in ipairs(guides) do
  local dir,name,file,compile,intro = table.unpack(g)
  local path = 'examples/' .. dir .. '/' .. file
  local body = '<p>' .. intro .. '</p><p>Save the following in a new directory.</p><figure><figcaption>' .. file .. '</figcaption>' .. source(read(path)) .. '</figure>'
  for _, extra in ipairs(extras[dir] or {}) do
    body = body .. '<figure><figcaption>' .. extra .. '</figcaption>' .. (extra:match('%.json$') and json or source)(read('examples/' .. dir .. '/' .. extra)) .. '</figure>'
  end
  body = body .. '<h3>Run it</h3><p>' .. tools[dir] .. ' With <a href="tools.html">phase8 and a player set up</a>, run this in the directory where you saved the files:</p>' .. shell((dir=='typescript' and 'npm install\n' or '') .. 'phase8 run ' .. file)
  local manual = '<details><summary>Inspect the generated Lua</summary>' .. shell((compile and compile .. '\n' or '') .. 'phase8 main.lua -o game.pico.lua') .. '</details>'
  panels[#panels+1] = panel(dir,name,body .. manual)
end
page('ball','Bouncing ball', [[<p class="lead">Draw a yellow ball that bounces across a dark blue screen.</p><p><code>_init</code> sets the starting position and speed. Each time PICO-8 calls <code>_update</code>, the ball moves two pixels. It reverses direction at x = 8 and x = 120. In <code>_draw</code>, clear the screen and draw a circle at the new position.</p><p>Choose a language to see the same program. PICO-8 Lua is the native reference.</p><div class="languages">]] .. table.concat(panels) .. '</div>')
