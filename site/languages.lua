-- Publish the same declaration files used for compiler checks, without bundling
-- them into a game. Relative links also work under the Pages project prefix.
return function(page, read, code, source, shell, json, escape, out, choices, figure, fold)
  local globals = {}
  for line in io.lines('bindings/api.txt') do
    if line:match('^[%a_][%w_]*$') then globals[#globals+1] = line end
  end
  local function file(name, text, render, public_name)
    public_name = public_name or name
    local f = assert(io.open(out .. '/files/' .. public_name,'wb'))
    assert(f:write(text .. '\n')); assert(f:close())
    local _, lines = text:gsub('\n','')
    local block = render(text,name)
    if lines+1 <= 40 then return figure(name,block) end
    return fold(name,block) .. '<p class="file-note"><a download="' .. name .. '" href="files/' .. public_name .. '">Download ' .. name .. '</a></p>'
  end
  local function header(lang, name)
    return file(name,read('bindings/' .. lang .. '/' .. name),source)
  end
  local function config(lang, name)
    return file(name,read('examples/' .. lang .. '/' .. name),json)
  end
  local intro = '<p>The phase8 project maintains these PICO-8 bindings for editors and type checkers.</p>'
  local links = {}
  for _,g in ipairs(choices) do links[#links+1] = '<li><a href="guide-' .. g[1] .. '.html">' .. g[2] .. '</a></li>' end
  local list = code(escape(table.concat(globals,', ')))
  page('languages','Language setup',intro .. '<ul>' .. table.concat(links) .. '</ul><h2 id="functions">Cartridge functions</h2>' .. list .. '<p><a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual</a></p>')
  local setup, notes = {}, {}
  setup.pico8 = [[<p>Open the <a href="https://www.lexaloffle.com/pico-8.php">PICO-8</a> code editor, paste the <a href="ball.html#pico8">native example</a> and press Ctrl+R. You can also open the <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/pico8/ball.p8">complete text cartridge</a> in a player. This cartridge runs without phase8.</p>]]
  setup.lua = '<p>Write local callback functions in <code>main.lua</code>. You do not need a separate language compiler.</p>'
  notes.lua = [[<h2>Optional editor setup</h2><p>For completion and type hints, install <a href="https://luals.github.io/#install">Lua Language Server</a>. Save the definitions as <code>types/pico8.lua</code> and the <a href="https://luals.github.io/wiki/configuration/">workspace settings</a> as <code>.luarc.json</code> beside <code>main.lua</code>. Do not import the definitions into the game.</p>]]
    .. header('lua','pico8.lua') .. file('.luarc.json','{\n  "workspace.library": ["./types"],\n  "runtime.version": "Lua 5.2",\n  "runtime.builtin": {"basic": "disable"}\n}',json,'luarc.json')
  setup.teal = [[<p>Install <a href="https://luarocks.org/modules/hisham/tl">Teal</a> so that <code>tl</code> is on your PATH. Save both files beside <code>main.tl</code> so Teal can load the console declarations without importing them into the game.</p>]]
    .. header('teal','pico8.d.tl') .. file('tlconfig.lua',read('examples/teal/tlconfig.lua'),source)
  notes.teal = [[<h2>Optional type check</h2><p>Teal can emit Lua even when it finds type errors. To check the game before building:</p>]]
    .. shell('tl check main.tl && phase8 build')
    .. '<p>Teal already defines <code>print</code> and <code>load</code>. To use their console signatures, bind them locally:</p>'
    .. source('local draw_text = print as Pico8Print\nlocal load_cart = load as Pico8Load')
  setup.fennel = [[<p>Install <a href="https://fennel-lang.org/setup">Fennel</a> so that <code>fennel</code> is on your PATH. Define callbacks by name, e.g. <code>(fn _draw [] (cls 1))</code>.</p>]]
  notes.fennel = [[<h2>Optional editor setup</h2><p>Put <code>flsproject.fnl</code> beside your entry file so <a href="https://git.sr.ht/~xerool/fennel-ls">fennel-ls</a> recognizes the console globals.</p>]]
    .. file('flsproject.fnl','{:extra-globals "' .. table.concat(globals,' ') .. '"}',source)
    .. shell('fennel-ls --lint main.fnl')
  setup.moonscript = [[<p>Install <code>moonc</code> from the <a href="https://luarocks.org/modules/leafo/moonscript">MoonScript LuaRock</a>. Define callbacks with <code>_draw = -&gt;</code>. Declare shared state outside the callbacks.</p>]]
  setup.yuescript = [[<p>Put the <a href="https://github.com/IppClub/YueScript/releases">YueScript compiler</a> on your PATH. Define callbacks with <code>_draw = -&gt;</code>. phase8 invokes <code>yue</code> with Lua 5.1 as the target.</p>]]
  setup.typescript = [[<p>Install <a href="https://nodejs.org/en/download">Node.js with npm</a>. Save the four files below beside <code>main.ts</code>. Install dependencies in this directory, not globally. The lockfile selects TypeScript 6.0.2 and TypeScriptToLua 1.37.5.</p>]]
    .. config('typescript','package.json') .. config('typescript','package-lock.json')
    .. config('typescript','tsconfig.json') .. header('typescript','pico8.d.ts') .. shell('npm ci')
    .. [[<p>phase8 searches from the entry directory upward for <code>node_modules/.bin/tstl</code>, including a copy installed at the workspace root. Subsequent builds do not run npm or npx.</p>]]
  notes.typescript = [[<h2>Writing the entry file</h2><p>The <a href="https://typescripttolua.github.io/docs/configuration/">compiler settings</a> target Lua 5.3 and omit the implicit receiver on function calls. The declarations describe console functions, not JavaScript implementations. Use <code>pico8Yield()</code> to emit <code>yield()</code>.</p>
<p>With <code>noImplicitGlobalVariables</code> enabled, TypeScriptToLua emits Lua locals for top level variables and functions in a script. Write <code>function _draw(): void</code> without an export. You do not need a module to keep game state private.</p>
<p>For a TypeScript array, <code>items[0]</code> reads the first item and compiles to <code>items[1]</code>. An index passed to a console function is an ordinary argument. Use <code>deli(items, 1)</code>, not <code>deli(items, 0)</code>, to remove the first item.</p>]]
  setup.luau = [[<p>Install <a href="https://darklua.com/docs/installation/">darklua</a> so that <code>darklua</code> is on your PATH. Save <code>darklua.json</code> beside <code>main.luau</code>. Its two <a href="https://darklua.com/docs/rules/">rules</a> remove type annotations and rewrite compound assignments such as <code>+=</code>. They do not provide Roblox services or the Luau standard library.</p>]]
    .. config('luau','darklua.json')
  notes.luau = [[<h2>Optional type check</h2><p>Install <a href="https://github.com/JohnnyMorganz/luau-lsp/releases">luau-lsp</a> and save the definitions beside your source. Use the standard platform, not the Roblox platform. The runner does not perform this check.</p>]]
    .. header('luau','pico8.d.luau') .. shell('luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau')
  local lua_types = 'mkdir -p types\nphase8 types > types/sprites.lua'
  local compiled_lua = '<p>If your tools read declarations for the compiled Lua, use:</p>' .. shell(lua_types)
    .. '<p>These declarations do not provide completion in the source language.</p>'
  local sprite_types = {
    lua = '<p>Save the sprite declarations in the Lua Language Server library configured above:</p>' .. shell(lua_types),
    teal = '<p>Keep the original console declarations and combine them with the sprite declarations:</p>'
      .. shell('{ cat pico8.d.tl; phase8 types; } > game.d.tl')
      .. '<p>In <code>tlconfig.lua</code>, set <code>global_env_def = "game"</code>.</p>',
    typescript = shell('phase8 types > sprites.d.ts')
      .. '<p>Add <code>sprites.d.ts</code> to the <code>files</code> list in <code>tsconfig.json</code>, alongside <code>pico8.d.ts</code> and <code>main.ts</code>.</p>',
    luau = shell('phase8 types > sprites.d.luau')
      .. '<p>In your editor, select the standard platform and list both definition files under <code>luau-lsp.types.definitionFiles</code>. To check the same files from the terminal:</p>'
      .. shell('luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau --definitions=@sprites=sprites.d.luau main.luau'),
    fennel = shell('phase8 types')
      .. '<p>Merge <code>sprites</code> from the output into the existing <code>:extra-globals</code> string in <code>flsproject.fnl</code>. This lets fennel-ls recognize the global but does not provide field completion.</p>',
    moonscript = compiled_lua,
    yuescript = compiled_lua,
  }
  for _,g in ipairs(choices) do
    local id,name = g[1],g[2]
    local body = setup[id]
    if id ~= 'pico8' then
      local entry = g[3]
      body = '<h2>One-time setup</h2><p>Install <a href="index.html">phase8</a>. To play the cartridge, also install a <a href="tools.html#player">player</a>.</p>' .. body
        .. '<p>Save this project file beside <code>' .. entry .. '</code>.</p>'
        .. figure('phase8.config.lua',source(read('examples/' .. id .. '/phase8.config.lua'),'phase8.config.lua'))
        .. '<p>Define callbacks such as <code>_draw</code> at the top level of the entry file. Helpers in imported modules stay private.</p>'
        .. '<h2>Run your game</h2><p>Build and play:</p>' .. shell('phase8 run')
        .. '<p>Write <code>game.p8</code> without opening a player:</p>' .. shell('phase8 build')
        .. '<p>To rebuild and play each time you save, run:</p>' .. shell('phase8 dev')
        .. (notes[id] or '')
        .. '<h2>Sprite names in your editor</h2><p>If you <a href="package.html#sprites">import PNGs</a>, generate definitions from your manifest:</p>'
        .. sprite_types[id]
        .. '<p>Generate them again when you add or rename sprites or change their tile shape. Do not require them in the game.</p>'
      if id ~= 'lua' and id ~= 'typescript' then
        body = body .. '<p>The runner compiles only the entry file; compile other ' .. name .. ' imports to <a href="modules.html">Lua modules</a> first.</p>'
      end
    end
    page('guide-' .. id,name .. ' setup',body .. '<p><a href="ball.html#' .. id .. '">Bouncing ball in ' .. name .. '</a> · <a href="languages.html#functions">All console functions</a></p>')
  end
end
