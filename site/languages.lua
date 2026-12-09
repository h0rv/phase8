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
  local links = {}
  for _,g in ipairs(choices) do links[#links+1] = '<li><a href="#guide-' .. g[1] .. '">' .. g[2] .. '</a></li>' end
  local sections = {
    '<p>Choose your language for setup instructions and PICO-8 editor definitions.</p><ul>' .. table.concat(links) .. '</ul>',
    '<h2 id="setup">Set up phase8</h2><p>Unless you work directly in <a href="#guide-pico8">PICO-8</a>, <a href="index.html#install">install phase8</a> and follow the setup instructions for your language. To play your game, also <a href="package.html#player">set up a player</a>.</p>',
    '<p>For sprite name completion, see <a href="package.html#sprite-types">Sprite names in your editor</a>.</p>',
  }
  local setup, entry_notes, notes = {}, {}, {}
  setup.pico8 = [[<p>Open the <a href="https://www.lexaloffle.com/pico-8.php">PICO-8</a> code editor, paste the <a href="ball.html#pico8">native example</a> and press Ctrl+R. You can also open the <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/pico8/ball.p8">complete text cartridge</a> in a player. This cartridge runs without phase8.</p>]]
  setup.lua = '<p>Lua needs no separate compiler.</p>'
  entry_notes.lua = '<p>Define callbacks such as <code>_draw</code> as local functions in <code>main.lua</code>.</p>'
  notes.lua = [[<h3>Optional editor setup</h3><p>For completion and type hints, install <a href="https://luals.github.io/#install">Lua Language Server</a>. Save the definitions as <code>types/pico8.lua</code> and the <a href="https://luals.github.io/wiki/configuration/">workspace settings</a> as <code>.luarc.json</code> beside <code>main.lua</code>. Do not import the definitions into the game.</p>]]
    .. header('lua','pico8.lua') .. file('.luarc.json','{\n  "workspace.library": ["./types"],\n  "runtime.version": "Lua 5.2",\n  "runtime.builtin": {"basic": "disable"}\n}',json,'luarc.json')
  setup.teal = [[<p>Install <a href="https://luarocks.org/modules/hisham/tl">Teal</a> with <code>tl</code> on your PATH. Save both files beside <code>main.tl</code>. Teal loads the declarations without a game import.</p>]]
    .. header('teal','pico8.d.tl') .. file('tlconfig.lua',read('examples/teal/tlconfig.lua'),source)
  notes.teal = [[<h3>Optional type check</h3><p>Teal can emit Lua despite type errors. Build only if the check passes:</p>]]
    .. shell('tl check main.tl && phase8 build')
    .. '<p>Teal already defines <code>print</code> and <code>load</code>. To use their console signatures, bind them locally:</p>'
    .. source('local draw_text = print as Pico8Print\nlocal load_cart = load as Pico8Load')
  setup.fennel = [[<p>Install <a href="https://fennel-lang.org/setup">Fennel</a> with <code>fennel</code> on your PATH.</p>]]
  entry_notes.fennel = '<p>Use named callbacks in <code>main.fnl</code>, e.g. <code>(fn _draw [] (cls 1))</code>.</p>'
  notes.fennel = [[<h3>Optional editor setup</h3><p>To lint with <a href="https://git.sr.ht/~xerool/fennel-ls">fennel-ls</a>, save these console globals beside <code>main.fnl</code>.</p>]]
    .. file('flsproject.fnl','{:extra-globals "button ' .. table.concat(globals,' ') .. '"}',source)
    .. shell('fennel-ls --lint main.fnl')
    .. [[<p>For completion after <code>button.</code>, install the Phase8 definitions for fennel-ls:</p>]]
    .. shell('dir="${XDG_DATA_HOME:-$HOME/.local/share}/fennel-ls/docsets"\nmkdir -p "$dir"\ncurl -fsSL https://raw.githubusercontent.com/h0rv/phase8/main/bindings/fennel/phase8.lua -o "$dir/phase8.lua"')
    .. [[<p>Add this entry inside the braces of <code>flsproject.fnl</code>, alongside <code>:extra-globals</code>:</p>]] .. source(':libraries {:phase8 true}','flsproject.fnl')
  setup.moonscript = [[<p>Install <code>moonc</code> from the <a href="https://luarocks.org/modules/leafo/moonscript">MoonScript LuaRock</a>.</p>]]
  entry_notes.moonscript = '<p>Define callbacks with <code>_draw = -&gt;</code>. Declare shared state outside the callbacks.</p>'
  setup.yuescript = [[<p>Put the <a href="https://github.com/IppClub/YueScript/releases">YueScript compiler</a> (<code>yue</code>) on your PATH. phase8 targets Lua 5.1.</p>]]
  entry_notes.yuescript = '<p>Define callbacks with <code>_draw = -&gt;</code>.</p>'
  setup.typescript = [[<p>Install <a href="https://nodejs.org/en/download">Node.js with npm</a>. Save these four files beside <code>main.ts</code>, then install the locked dependencies in that directory:</p>]]
    .. config('typescript','package.json') .. config('typescript','package-lock.json')
    .. config('typescript','tsconfig.json') .. header('typescript','pico8.d.ts') .. shell('npm ci')
    .. [[<p>phase8 uses <code>node_modules/.bin/tstl</code> from the entry directory or a parent directory. Builds do not run npm or npx.</p>]]
  entry_notes.typescript = [[<h3>Writing the entry file</h3><p>Declare <code>function _draw(): void</code> without an export. With <code>noImplicitGlobalVariables</code>, top level script functions and variables compile to Lua locals.</p>
<p>The <a href="https://typescripttolua.github.io/docs/configuration/">compiler settings</a> target Lua 5.3 without implicit receivers. The declarations describe PICO-8 functions. Call <code>pico8Yield()</code> for <code>yield()</code>.</p>
<p><code>items[0]</code> compiles to <code>items[1]</code>, but console function arguments keep their value. Use <code>deli(items, 1)</code> to remove the first item.</p>]]
  setup.luau = [[<p>Install <a href="https://darklua.com/docs/installation/">darklua</a> so that <code>darklua</code> is on your PATH. Save <code>darklua.json</code> beside <code>main.luau</code>. Its two <a href="https://darklua.com/docs/rules/">rules</a> remove type annotations and rewrite compound assignments such as <code>+=</code>. They do not provide Roblox services or the Luau standard library.</p>]]
    .. config('luau','darklua.json')
  notes.luau = [[<h3>Optional type check</h3><p>Install <a href="https://github.com/JohnnyMorganz/luau-lsp/releases">luau-lsp</a> and save the definitions beside your source. Use the standard platform, not the Roblox platform. The runner does not perform this check.</p>]]
    .. header('luau','pico8.d.luau') .. shell('luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau')
  for _,g in ipairs(choices) do
    local id,name = g[1],g[2]
    local body = setup[id]
    if id ~= 'pico8' then
      local entry = g[3]
      body = body .. '<h3>Project file</h3><p>Save this project file beside <code>' .. entry .. '</code>.</p>'
        .. figure('phase8.config.lua',source(read('examples/' .. id .. '/phase8.config.lua'),'phase8.config.lua'))
        .. (entry_notes[id] or '<p>Define callbacks such as <code>_draw</code> at the top level of the entry file.</p>')
      if id ~= 'lua' and id ~= 'typescript' then
        body = body .. '<p>phase8 compiles only the entry file. Compile any ' .. name .. ' imports to <a href="package.html#modules">Lua modules</a> first.</p>'
      end
      body = body .. (notes[id] or '')
    end
    sections[#sections+1] = '<section id="guide-' .. id .. '"><h2>' .. name .. '</h2>' .. body
      .. '<p><a href="ball.html#' .. id .. '">Bouncing ball in ' .. name .. '</a></p></section>'
  end
  sections[#sections+1] = '<h2 id="run">Run your game</h2><p>From the directory containing <code>phase8.config.lua</code>, build and play once:</p>' .. shell('phase8 run')
    .. '<p>Rebuild and play each time you save:</p>' .. shell('phase8 dev')
    .. '<p>Write <code>game.p8</code> without opening a player:</p>' .. shell('phase8 build')
  sections[#sections+1] = '<h2 id="functions">Cartridge functions</h2>' .. code(escape(table.concat(globals,', ')))
    .. '<p><a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual</a></p>'
  local body = table.concat(sections)
  page('languages','Language setup',body)
end
