-- Publish the same declaration files used for compiler checks, without bundling
-- them into a game. Relative links also work under the Pages project prefix.
return function(page, read, code, source, shell, json, escape, out, choices)
  local globals = {}
  for line in io.lines('bindings/api.txt') do
    if line:match('^[%a_][%w_]*$') then globals[#globals+1] = line end
  end
  local function file(name, text, render, expanded, public_name)
    public_name = public_name or name
    local f = assert(io.open(out .. '/files/' .. public_name,'wb'))
    assert(f:write(text .. '\n')); assert(f:close())
    local link = '<p><a download="' .. name .. '" href="files/' .. public_name .. '">Download ' .. name .. '</a></p>'
    if not render then return link end
    return link .. '<details' .. (expanded and ' open' or '') .. '><summary>View ' .. name .. '</summary>' .. render(text) .. '</details>'
  end
  local function header(lang, name)
    return file(name,read('bindings/' .. lang .. '/' .. name),source)
  end
  local function config(lang, name)
    return file(name,read('examples/' .. lang .. '/' .. name),json,true)
  end
  local intro = '<p>The phase8 project maintains these PICO-8 bindings for editors and type checkers.</p>'
  local links = {}
  for _,g in ipairs(choices) do links[#links+1] = '<li><a href="guide-' .. g[1] .. '.html">' .. g[2] .. '</a></li>' end
  local list = code(escape(table.concat(globals,', ')))
  page('languages','Language setup',intro .. '<ul>' .. table.concat(links) .. '</ul><h2 id="functions">Cartridge functions</h2>' .. list .. '<p><a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual</a></p>')
  local function build(frontend)
    local translate = 'phase8 main.lua -o game.pico.lua'
    return '<h2>Build PICO-8 source</h2>' .. shell(frontend and (frontend .. ' &&\n  ' .. translate) or translate)
  end
  local setup = {}
  setup.pico8 = [[<p>Open the <a href="https://www.lexaloffle.com/pico-8.php">PICO-8</a> code editor, paste the <a href="ball.html#pico8">native example</a> and press Ctrl+R. You can also open the <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/pico8/ball.p8">complete text cartridge</a> in a player. This native cartridge needs no frontend or phase8 build step and was tested with <a href="https://github.com/jtothebell/fake-08/commit/814991a2571ad3970e386cef48f3b148aa1c27b9">FAKE-08 revision 814991a</a>.</p>]]
  setup.lua = [[<p>Write global callback functions in <code>main.lua</code>. Compile directly with <a href="index.html">phase8</a> (tested on Lua 5.4.9).</p>]] .. build() .. [[
<h2>Optional editor setup</h2><p>For completion and type hints, install <a href="https://luals.github.io/#install">Lua Language Server</a> (tested with 3.19.2). Save the definitions as <code>types/pico8.lua</code> and the <a href="https://luals.github.io/wiki/configuration/">workspace settings</a> as <code>.luarc.json</code> beside <code>main.lua</code>. Do not import the definitions into the game.</p>]]
    .. header('lua','pico8.lua') .. file('.luarc.json','{\n  "workspace.library": ["./types"],\n  "runtime.version": "Lua 5.2",\n  "runtime.builtin": {"basic": "disable"}\n}',json,true,'luarc.json')
  setup.teal = [[<p>Use <a href="https://luarocks.org/modules/hisham/tl">Teal</a> (tested with <code>tl</code> 0.24.8 on Lua 5.4.9). Save both files beside <code>main.tl</code> so Teal can load the console declarations without importing them into the game.</p>]]
    .. header('teal','pico8.d.tl') .. file('tlconfig.lua',read('examples/teal/tlconfig.lua'),source)
    .. [[<p>The runner uses <code>tl gen</code>, which can write Lua even when the code has type errors. To stop the build on a type error, check first:</p>]]
    .. build('tl check main.tl && tl gen --gen-target 5.3 --gen-compat off main.tl')
    .. '<p>Teal already defines <code>print</code> and <code>load</code>. To use their console signatures, bind them locally:</p>'
    .. source('local draw_text = print as Pico8Print\nlocal load_cart = load as Pico8Load')
  setup.fennel = [[<p>Install <a href="https://fennel-lang.org/setup">Fennel</a> so that <code>fennel</code> is on your PATH. Tested with Fennel 1.6.1 on Lua 5.4.9. The example defines a local function named <code>draw</code>. Use <code>(global _draw draw)</code> to give the console a callback without using <code>_G</code>.</p>]]
    .. build('fennel --compile main.fnl > main.lua')
    .. [[<p>A warning about stripping the entry file’s final return is expected for this example.</p>
<h2>Optional editor setup</h2><p>Put <code>flsproject.fnl</code> beside your entry file so <a href="https://git.sr.ht/~xerool/fennel-ls">fennel-ls</a> (tested with 0.2.4) recognizes console globals. The compiler does not read this editor setting.</p>]]
    .. file('flsproject.fnl','{:extra-globals "' .. table.concat(globals,' ') .. '"}',source)
    .. shell('fennel-ls --lint main.fnl')
  setup.moonscript = [[<p>Install <code>moonc</code> from the <a href="https://luarocks.org/modules/leafo/moonscript">MoonScript LuaRock</a> (tested with 0.8.0 on Lua 5.4.9). Use <code>export</code> for console callbacks and <code>local x, dx</code> for state shared between them.</p>]]
    .. build('moonc -p main.moon > main.lua')
  setup.yuescript = [[<p>Put the <a href="https://github.com/IppClub/YueScript/releases">YueScript compiler</a> on your PATH (tested with <code>yue</code> 0.34.3). Use <code>global</code> for callbacks and compile the entry file to Lua 5.1.</p>]]
    .. build('yue --target 5.1 -o main.lua main.yue')
  setup.typescript = [[<p>Install <a href="https://nodejs.org/en/download">Node.js with npm</a> (tested with Node 26.14.0 and npm 11.21.3). Save the four files below beside <code>main.ts</code>. Install dependencies in this directory, not globally. The lockfile selects TypeScript 6.0.2 and TypeScriptToLua 1.37.5.</p>]]
    .. config('typescript','package.json') .. file('package-lock.json',read('examples/typescript/package-lock.json'))
    .. config('typescript','tsconfig.json') .. header('typescript','pico8.d.ts') .. shell('npm ci') .. build('npm run build')
    .. [[<p>Alternatively, use <code>npx tstl</code> in place of <code>npm run build</code> to write <code>main.lua</code>. The <a href="https://typescripttolua.github.io/docs/configuration/">compiler settings</a> target Lua 5.3 and omit the implicit receiver on function calls. The declarations describe console functions, not JavaScript implementations. Use <code>pico8Yield()</code> to emit <code>yield()</code>.</p>
<p>Keep the example entry a script without imports or exports so its callbacks are globals. Its top level <code>let x</code> and <code>let dx</code> also produce globals, not Lua locals. Variables declared inside a callback can be local to that call.</p>
<p>For a TypeScript array, <code>items[0]</code> reads the first item and compiles to <code>items[1]</code>. An index passed to a console function is an ordinary argument. Use <code>deli(items, 1)</code>, not <code>deli(items, 0)</code>, to remove the first item.</p>]]
  setup.luau = [[<p>Install <a href="https://darklua.com/docs/installation/">darklua</a> so that <code>darklua</code> is on your PATH. Tested with 0.19.0. Save <code>darklua.json</code> beside <code>main.luau</code>. Its two <a href="https://darklua.com/docs/rules/">rules</a> remove type annotations and rewrite compound assignments such as <code>+=</code>. They do not provide Roblox services or the Luau standard library.</p>]]
    .. config('luau','darklua.json') .. build('darklua process --config darklua.json main.luau main.lua')
    .. [[<h2>Optional type check</h2><p>Install <a href="https://github.com/JohnnyMorganz/luau-lsp/releases">luau-lsp</a> (tested with 1.70.1) and save the definitions beside your source. Use the standard platform, not the Roblox platform. The runner does not perform this check.</p>]]
    .. header('luau','pico8.d.luau') .. shell('luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau')
  for _,g in ipairs(choices) do
    local id,name = g[1],g[2]
    local body = setup[id]
    if id ~= 'pico8' then
      local entry = g[3]
      body = body .. '<h2>Play instead</h2><p>With <a href="index.html">phase8</a> and a <a href="tools.html#player">player</a> installed, run the source directly:</p>' .. shell('phase8 run ' .. entry)
      if id ~= 'lua' and id ~= 'typescript' then
        body = body .. '<p>The runner compiles only the entry file; compile other ' .. name .. ' imports to <a href="modules.html">Lua modules</a> first.</p>'
      end
    end
    page('guide-' .. id,name .. ' setup',body .. '<p><a href="ball.html#' .. id .. '">Bouncing ball in ' .. name .. '</a> · <a href="languages.html#functions">All console functions</a></p>')
  end
end
