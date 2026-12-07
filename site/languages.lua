-- Publish the same declaration files used for compiler checks, without bundling
-- them into a game. Relative links also work under the Pages project prefix.
return function(page, read, code, source, shell, json, escape, out, choices)
  local globals = {}
  for line in io.lines('bindings/api.txt') do
    if line:match('^[%a_][%w_]*$') then globals[#globals+1] = line end
  end
  local function file(name, text, render, expanded)
    local f = assert(io.open(out .. '/files/' .. name,'wb'))
    assert(f:write(text .. '\n')); assert(f:close())
    return '<p><a download href="files/' .. name .. '">Download ' .. name .. '</a></p><details' .. (expanded and ' open' or '') .. '><summary>View ' .. name .. '</summary>' .. render(text) .. '</details>'
  end
  local function header(lang, name)
    return file(name,read('bindings/' .. lang .. '/' .. name),source)
  end
  local function config(lang, name)
    return file(name,read('examples/' .. lang .. '/' .. name),json,true)
  end
  local intro = '<p>PICO-8 supplies these functions when the cartridge runs. Choose your language for its compiler settings and declaration files.</p>'
  local links = {}
  for _,g in ipairs(choices) do links[#links+1] = '<li><a href="guide-' .. g[1] .. '.html">' .. g[2] .. '</a></li>' end
  local list = code(escape(table.concat(globals,', ')))
  page('languages','Language setup',intro .. '<ul>' .. table.concat(links) .. '</ul><h2 id="functions">Cartridge functions</h2><p>These ' .. #globals .. ' names cover the public functions documented in the <a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 0.2.7 manual</a> and its <a href="https://www.lexaloffle.com/dl/docs/pico-8_changelog.txt">version history</a>, including legacy aliases. Your game defines the callbacks <code>_init</code>, <code>_update</code> or <code>_update60</code>, and <code>_draw</code>. They are not builtins. Console commands and operators are not functions either.</p>' .. list)
  local setup = {}
  setup.pico8 = '<p>Call console functions directly in the cartridge editor. You do not need a header or compiler.</p>'
  setup.lua = '<p>Call console functions as globals. For completion and type hints in Lua Language Server, save the editor definitions in <code>types/pico8.lua</code>. Add that directory to your workspace in <code>.luarc.json</code>:</p>' .. json('{\n  "workspace.library": ["./types"],\n  "runtime.version": "Lua 5.2",\n  "runtime.builtin": {"basic": "disable"}\n}') .. header('lua','pico8.lua') .. '<p>Do not import the editor definitions into your game.</p>'
  setup.typescript = '<p>In your game directory, install <a href="https://typescripttolua.github.io/">TypeScriptToLua</a> and its matching TypeScript version:</p>' .. shell('npm install -D typescript@6.0.2 typescript-to-lua@1.37.5') .. '<p>Save the declarations and compiler settings beside <code>main.ts</code>. The declarations describe the console functions. The compiler settings keep those calls free of implicit receiver arguments.</p>' .. header('typescript','pico8.d.ts') .. '<p>Use <code>pico8Yield()</code> for the console function <code>yield</code>, a reserved word in strict TypeScript. The compiler emits <code>yield()</code>.</p>' .. config('typescript','tsconfig.json') .. '<h2>Compile</h2><p>Run the compiler from the directory containing <code>tsconfig.json</code>:</p>' .. shell('npx tstl') .. '<p>For <code>npm run build</code>, use this <code>package.json</code>:</p>' .. config('typescript','package.json') .. '<p>Both commands write <code>main.lua</code>. To play:</p>' .. shell('phase8 run main.ts')
  setup.teal = '<p>Save the environment declarations beside <code>main.tl</code>. These definitions are for the checker. Do not import them as a Lua module.</p>' .. header('teal','pico8.d.tl') .. '<p>Tell Teal to load this environment with <code>tlconfig.lua</code>:</p>' .. file('tlconfig.lua',read('examples/teal/tlconfig.lua'),source) .. shell('tl check main.tl\ntl gen --gen-target 5.3 --gen-compat off main.tl') .. '<p>Teal already defines some Lua helpers. To use the PICO-8 signatures for <code>print</code> and <code>load</code>, bind them locally:</p>' .. source('local draw_text = print as Pico8Print\nlocal load_cart = load as Pico8Load')
  setup.luau = '<p>Save <code>pico8.d.luau</code> for the Luau language server. This file describes the PICO-8 globals for editor checks. Save <code>darklua.json</code> beside <code>main.luau</code> to compile the game.</p>' .. header('luau','pico8.d.luau') .. config('luau','darklua.json') .. '<p>To check your game with <a href="https://github.com/JohnnyMorganz/luau-lsp">luau-lsp</a>, run:</p>' .. shell('luau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau') .. '<p>These definitions extend the standard Luau environment. Passing the checker does not make Luau library functions available on the console.</p>'
  setup.fennel = '<p>Install <a href="https://fennel-lang.org/">Fennel</a> and run:</p>' .. shell('phase8 run main.fnl') .. '<p>Phase8 invokes Fennel. Console functions such as <code>cls</code> and <code>circfill</code> need no declarations.</p><h2>Editor diagnostics</h2><p>If you use <a href="https://git.sr.ht/~xerool/fennel-ls">fennel-ls</a>, place this file at the root of your game to recognize PICO-8 globals:</p>' .. file('flsproject.fnl','{:extra-globals "' .. table.concat(globals,' ') .. '"}',source)
  setup.moonscript = '<p>Use PICO-8 functions directly. To make a callback visible to the console, declare it with <code>export</code>. MoonScript does not need a declaration file.</p>' .. shell('moonc -p main.moon > main.lua')
  setup.yuescript = '<p>Use PICO-8 functions directly and declare your callbacks with <code>global</code>. YueScript does not need a declaration file.</p>' .. shell('yue --target 5.1 -o main.lua main.yue')
  for _,g in ipairs(choices) do
    local id,name = g[1],g[2]
    page('guide-' .. id,name .. ' setup',setup[id] .. '<p><a href="ball.html#' .. id .. '">Bouncing ball in ' .. name .. '</a> · <a href="languages.html#functions">All console functions</a></p>')
  end
end
