return function(page, source, shell, figure, raw)
  page('assets','Sprites and sound', [[<h2 id="sprites">Draw sprites from PNGs</h2>
<p>Draw a knight and a chest using art from Kenney's <a href="https://kenney.nl/assets/tiny-dungeon">Tiny Dungeon</a> pack (<a href="https://github.com/h0rv/phase8/blob/main/examples/kenney-assets/License.txt">CC0</a>). PNG imports need uv or Python 3.11 or later with Pillow.</p>
<p>Save <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/kenney-assets/hero.png" download="hero.png">hero.png</a>, <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/kenney-assets/tiles.png" download="tiles.png">tiles.png</a> and <a href="https://raw.githubusercontent.com/h0rv/phase8/main/examples/kenney-assets/audio.p8" download="audio.p8">audio.p8</a> in your game directory. Save this project file beside them:</p>]] .. figure('phase8.config.lua',source(raw('examples/kenney-assets/phase8.config.lua'),'phase8.config.lua')) .. [[
<p>The knight uses the whole 16 by 16 image. For the chests, <code>region</code> selects a 32 by 16 rectangle starting at pixel (96, 112). With <code>tile = 16</code>, the left tile becomes <code>sprites.tiles[1]</code> (open chest) and the right tile becomes <code>sprites.tiles[2]</code> (closed chest).</p>
<p>Save this as <code>game.lua</code>. Use the names from the project file instead of sprite sheet numbers:</p>]] .. figure('game.lua',source([[function _draw()
  cls(1)
  spr(sprites.hero, 8, 8, 2, 2)
  spr(sprites.tiles[2], 32, 8, 2, 2)
end]],'game.lua')) .. [[
<p>The last two arguments to <code>spr()</code> give the width and height in 8 pixel cells. Use <code>2, 2</code> for a 16 by 16 sprite. Omit them for an 8 by 8 sprite.</p>
<p>With a <a href="tools.html#player">player installed</a>, run this from the game directory:</p>]] .. shell('phase8 run') .. [[
<p>To rebuild when a PNG changes, use <a href="tools.html#dev">reload on save</a>. To import art into an existing sprite sheet, see the <a href="https://github.com/h0rv/phase8/blob/main/docs/SPEC.md#png-sprites">rules for packing tiles and replacing occupied sprites</a>.</p>
<h2 id="audio">Play sounds and music</h2>
<p>The <code>cartridge</code> setting keeps the sounds and music from <code>audio.p8</code>. Edit that file in PICO-8, not the generated <code>game.p8</code>.</p>
<p>The <a href="https://github.com/h0rv/phase8/tree/main/examples/kenney-assets">playable treasure hunt</a> plays sound effect 0 when you collect a chest:</p>]] .. source('sfx(0)') .. [[
<p>When you collect the last chest, it starts music pattern 0 instead:</p>]] .. source('music(0)') .. [[
<p>Call these functions when the event happens, not on every draw.</p>
<h2 id="sprite-types">Sprite names in your editor</h2>
<p>Sprite names work in the game without editor setup. If you want editor support, follow the instructions for your language from the game directory.</p>
<div class="editor-setups"><details><summary>Lua</summary><p>Save declarations for LuaLS:</p>]] .. shell('mkdir -p types\nphase8 types > types/sprites.lua') .. [[</details>
<details><summary>TypeScript</summary>]] .. shell('phase8 types > sprites.d.ts') .. [[<p>Add <code>sprites.d.ts</code> to <code>files</code> in <code>tsconfig.json</code>.</p></details>
<details><summary>Teal</summary><p>Combine the PICO-8 and sprite declarations in one file:</p>]] .. shell('{ cat pico8.d.tl; phase8 types; } > game.d.tl') .. [[<p>Set <code>global_env_def</code> to <code>"game"</code> in <code>tlconfig.lua</code>.</p></details>
<details><summary>Luau</summary>]] .. shell('phase8 types > sprites.d.luau') .. [[<p>Add <code>sprites.d.luau</code> alongside <code>pico8.d.luau</code> in your editor's <code>luau-lsp.types.definitionFiles</code> setting.</p></details>
<details><summary>Fennel</summary><p>If fennel-ls reports an unknown global, append <code>sprites</code> to the space-separated names in <code>:extra-globals</code> in <code>flsproject.fnl</code>. This clears the warning but does not add completion for names like <code>hero</code>.</p></details>
<details><summary>MoonScript and YueScript</summary><p>phase8 does not provide sprite name completion for these languages.</p></details></div>
<p>Regenerate declarations if you change the names in the asset list or switch between a single image and a tiled sheet. Editing pixels needs no editor update.</p>]])
end
