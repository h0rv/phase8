-- Render a single static page. The code sample comes from the tested game.
local f = assert(io.open('tests/fixtures/game/steer.lua', 'r'))
local source = assert(f:read('a')):gsub('%s+$', '')
f:close()
source = source:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;')

io.write([[<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="description" content="Compile Lua, Fennel, Teal and MoonScript games for PICO-8.">
<title>phase8 · Lua for PICO-8</title>
<link rel="icon" href="lua_pico_8.png">
<link rel="stylesheet" href="style.css">
</head>
<body>
<header><a class="wordmark" href="#top">phase8</a><nav aria-label="Main"><a href="#start">Quick start</a><a href="https://github.com/h0rv/phase8">Source</a></nav></header>
<main id="top">
<section class="intro">
  <div><h1>Lua games<br>for PICO-8.</h1>
  <p>Write your game in Lua, Fennel, Teal or MoonScript. Phase8 bundles the modules and translates the code to PICO-8 Lua.</p>
  <a class="button" href="phase8.lua" download>Download phase8.lua</a></div>
  <figure><img src="lua_pico_8.png" width="168" height="168" alt="Pixel art Lua moon"><figcaption>PHASE8 <span>●</span></figcaption></figure>
</section>
<section id="start"><h2>Build a cartridge</h2>
<p>Clone the source. With <a href="https://mise.jdx.dev/">mise</a> and a C compiler with make installed, run:</p>
<pre><code>git clone https://github.com/h0rv/phase8.git
cd phase8
mise trust &amp;&amp; mise install
mise run cart tests/fixtures/game/main.lua beacon.p8</code></pre>
<p>Open <a href="beacon.p8" download>beacon.p8</a> in PICO-8. Move left or right to collect the gold beacon.</p>
</section>
<section><h2>Inside the game</h2>
<p>The entry file defines <code>_update60</code> and <code>_draw</code>. It calls <code>require("steer")</code> for movement.</p>
<div class="sample"><div class="filename">steer.lua</div><pre><code>]], source, [[</code></pre></div>
<p>For another language, pass its entry file to the same <code>cart</code> command. See the <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/fennel">Fennel</a>, <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/teal">Teal</a> and <a href="https://github.com/h0rv/phase8/tree/main/tests/fixtures/moon">MoonScript</a> examples.</p>
</section>
<section><h2>Just want the Lua?</h2>
<p>The standalone compiler needs Lua 5.4 or 5.5. No mise or Fennel needed.</p>
<pre><code>lua phase8.lua main.lua -o game.pico.lua</code></pre>
<p>Read the <a href="https://github.com/h0rv/phase8/blob/main/docs/compatibility.md">compatibility notes</a> before relying on desktop Lua arithmetic or library behavior.</p>
</section>
</main>
<footer><span>phase8</span><a href="https://github.com/h0rv/phase8/blob/main/docs/SPEC.md">Compiler spec</a></footer>
</body></html>
]])
