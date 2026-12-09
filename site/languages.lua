return function(page, shell, choices)
  local setup = {
    pico8 = 'You can also open <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/pico8/ball.p8">ball.p8</a> directly in PICO-8 and press Ctrl+R.',
    lua = 'Lua needs no separate compiler.',
    teal = 'Install <a href="https://luarocks.org/modules/hisham/tl">Teal</a> so you can run <code>tl</code>.',
    fennel = 'Install <a href="https://fennel-lang.org/setup">Fennel</a> so you can run <code>fennel</code>.',
    moonscript = 'Install the <a href="https://luarocks.org/modules/leafo/moonscript">MoonScript LuaRock</a> for the <code>moonc</code> compiler.',
    yuescript = 'Install the <a href="https://github.com/IppClub/YueScript/releases">YueScript compiler</a> so you can run <code>yue</code>.',
    typescript = 'Install <a href="https://nodejs.org/en/download">Node.js with npm</a>. Install the project dependencies after creating the example.',
    luau = 'Install <a href="https://darklua.com/docs/installation/">darklua</a> to compile Luau to Lua. Roblox services are not available on PICO-8.',
  }
  local sections = {[[<h2 id="setup">Start a project</h2><p><a href="index.html#install">Install phase8</a> and choose a language below. Run its commands in an empty directory. The game can use <a href="package.html#buttons">button names</a>, <a href="package.html#palette">palette colors</a> and <a href="package.html#screen">screen dimensions</a> without imports when built with phase8. To play it, <a href="package.html#player">install a player</a>.</p>]]}
  for _,g in ipairs(choices) do
    local id, name, entry = table.unpack(g)
    local anchor = 'guide-' .. id
    local commands = 'phase8 init ' .. id .. (id == 'typescript' and '\nnpm ci' or '') .. '\nphase8 run'
    local body = '<p>' .. setup[id] .. '</p>' .. shell(commands)
      .. '<p id="' .. anchor .. '-project-file">Edit <code>' .. entry .. '</code> to change the <a href="ball.html#' .. id .. '">bouncing ball</a>.</p>'
    if id == 'typescript' then
      body = body .. '<p id="guide-typescript-writing-the-entry-file">Define callbacks such as <code>_draw</code> without an export.</p>'
    elseif id == 'teal' then
      body = body .. '<p id="guide-teal-optional-type-check">To check the types before building:</p>' .. shell('tl check main.tl')
    elseif id == 'luau' then
      body = body .. '<p id="guide-luau-optional-type-check">For a separate type check, install <a href="https://github.com/JohnnyMorganz/luau-lsp/releases">luau-lsp</a> and run these commands in the project directory:</p>' .. shell('phase8 editor\nluau-lsp analyze --platform=standard --definitions=@pico8=pico8.d.luau main.luau')
    elseif id == 'fennel' then
      body = body .. '<p id="guide-fennel-optional-editor-setup">To check the game with <a href="https://git.sr.ht/~xerool/fennel-ls">fennel-ls</a>, install the console definitions first:</p>' .. shell('phase8 editor\nfennel-ls --lint main.fnl') .. '<p>For input, see <a href="package.html#buttons">button names</a> and the <a href="package.html#mouse">devkit mouse example</a>.</p>'
    elseif id == 'lua' then
      body = body .. '<p id="guide-lua-optional-editor-setup">For completions in <a href="https://luals.github.io/">Lua Language Server</a>, install the <a href="#editor">editor files</a>.</p>'
    end
    sections[#sections+1] = '<section id="' .. anchor .. '"><h2>' .. name .. '</h2>' .. body .. '</section>'
  end
  sections[#sections+1] = [[<h2 id="editor">Optional editor files</h2><p>If you use a language server, install its project definitions from the directory containing <code>phase8.config.lua</code>. This step is separate from installing the language server and is not required to play.</p>]] .. shell('phase8 editor')
  sections[#sections+1] = [[<h2 id="run">Build and run</h2><p>Build the cartridge without a player:</p>]] .. shell('phase8 build') .. '<p>Build and play once:</p>' .. shell('phase8 run') .. '<p>With <a href="package.html#shrinko8">shrinko8</a> installed, rebuild when you save:</p>' .. shell('phase8 dev')
  sections[#sections+1] = [[<h2 id="functions">Cartridge functions</h2><p>See the <a href="https://www.lexaloffle.com/dl/docs/pico-8_manual.html">PICO-8 manual</a> for drawing, sound and input functions.</p>]]
  page('languages','Language setup',table.concat(sections))
end
