local out, previews = assert(arg[1]), assert(arg[2])
local base = 'https://horv.co/phase8/'
local repo = 'https://github.com/h0rv/phase8'
local topics = {{'index','Get started'},{'tools','Run a game'},{'languages','Language setup'},{'modules','Import modules'},{'package','Package a cartridge'},{'compatibility','Runtime limits'},{'ball','Bouncing ball'}}
local choices = {
  {'pico8','PICO-8 Lua','ball.p8','https://www.lexaloffle.com/pico-8.php'},
  {'lua','Lua','main.lua','https://www.lua.org/'},
  {'teal','Teal','main.tl','https://teal-language.org/'},
  {'fennel','Fennel','main.fnl','https://fennel-lang.org/'},
  {'moonscript','MoonScript','main.moon','https://moonscript.org/'},
  {'yuescript','YueScript','main.yue','https://yuescript.org/'},
  {'typescript','TypeScript','main.ts','https://www.typescriptlang.org/'},
  {'luau','Luau','main.luau','https://luau.org/'},
}
local descriptions = {
  index='phase8 is a Lua toolchain for PICO-8.',
  tools='Build and play a temporary cartridge with PICO-8, FAKE-08 or a custom player.',
  languages='Compiler commands, project settings and console API declarations for PICO-8 games.',
  modules='Bundle Lua modules with literal require calls and configure their search paths.',
  package='Build a PICO-8 cartridge with phase8.config.lua. Configure shrinko8 or your own processor and look up every project setting.',
  compatibility='Number formats, array indexes, library calls and cartridge size limits on PICO-8.',
  ball='Compare a bouncing ball in eight languages, with compiled Lua and token counts.',
}
for _,g in ipairs(choices) do descriptions['guide-' .. g[1]] = 'Write and run the PICO-8 bouncing ball example in ' .. g[2] .. '.' end
local function escape(s)
  return (s:gsub('&','&amp;'):gsub('<','&lt;'):gsub('>','&gt;'))
end
local function attribute(s) return (escape(s):gsub('"','&quot;')) end
local function raw(path)
  local f = assert(io.open(path,'rb')); local s = assert(f:read('a')); assert(f:close()); return s
end
local function read(path) return (raw(path):gsub('%s+$','')) end
local function write(path,text)
  local f = assert(io.open(out .. '/' .. path,'wb')); assert(f:write(text)); assert(f:close())
end
local keywords = {}
for w in ('integer number void string boolean any unknown nil true false'):gmatch('%S+') do keywords[w] = 'type' end
for w in ('function local end fn global var set export if when or then let return declare type class record interface const extends else elseif'):gmatch('%S+') do keywords[w] = 'kw' end
local function code(s) return '<pre><code>' .. s .. '</code></pre>' end
local function source(s, filename)
  local ts = filename and filename:match('%.ts$')
  local fnl = filename and filename:match('%.fnl$')
  local parts, i = {}, 1
  while i <= #s do
    local c, pair = s:sub(i,i), s:sub(i,i+1)
    local token, class
    if (ts and pair=='//') or (fnl and c==';') or (not ts and not fnl and pair=='--') then
      token, class = s:match('^[^\n]+',i), 'comment'
    elseif c=='"' or c=="'" then
      local j = i+1
      while j<=#s and s:sub(j,j)~=c do j = j + (s:sub(j,j)=='\\' and 2 or 1) end
      token, class = s:sub(i,j), 'str'
    elseif fnl and c==':' then
      token, class = s:match('^:[%w_%-]+',i) or c, 'type'
    elseif c:match('[%a_]') then
      token = s:match('^[%w_]+',i); class = keywords[token]
    elseif c:match('%d') then
      token, class = s:match('^[%d%.]+',i), 'literal'
    else token = c end
    parts[#parts+1] = class and ('<span class="' .. class .. '">' .. escape(token) .. '</span>') or escape(token)
    i = i+#token
  end
  return code(table.concat(parts))
end
local function shell(s)
  return code(('\n' .. escape(s)):gsub('\n([%w_.]+)', '\n<span class="cmd">%1</span>'):sub(2))
end
local function json(s)
  local parts, i = {}, 1
  while i <= #s do
    local stop, class = i, nil
    if s:sub(i,i) == '"' then
      stop = i + 1
      while stop <= #s and s:sub(stop,stop) ~= '"' do stop = stop + (s:sub(stop,stop) == '\\' and 2 or 1) end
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
local function figure(name,content) return '<figure><figcaption>' .. name .. '</figcaption>' .. content .. '</figure>' end
local function fold(name, content)
  return '<details class="file-fold"><summary><code>' .. name .. '</code><span class="show-code">Show code</span><span class="hide-code">Hide code</span></summary>' .. content .. '</details>'
end
local function nav(current, body)
  local function link(id, title)
    return ('<a href="%s.html"%s>%s</a>'):format(id, id==current and ' aria-current="page"' or '', title)
  end
  local links = {}
  for _,topic in ipairs(topics) do
    local id, title = topic[1], topic[2]
    local children = {}
    if id == 'languages' then
      for _,lang in ipairs(choices) do
        children[#children+1] = '<li>' .. link('guide-' .. lang[1],lang[2]) .. '</li>'
      end
    end
    if id == current and id ~= 'ball' then
      for anchor, heading in body:gmatch('<h[23] id="([%w%-]+)">([^<]+)</h[23]>') do
        children[#children+1] = ('<li><a href="#%s">%s</a></li>'):format(anchor,heading)
      end
    end
    local subtree = #children > 0 and '<ul>' .. table.concat(children) .. '</ul>' or ''
    links[#links+1] = '<li>' .. link(id,title) .. subtree .. '</li>'
  end
  return '<nav aria-label="Documentation"><ul>' .. table.concat(links) .. '</ul></nav>'
end
local function sequence(id)
  local links = {}
  local order = topics
  if id:match('^guide%-') then
    order = {{'languages','Language setup'}}
    for _,g in ipairs(choices) do order[#order+1] = {'guide-' .. g[1],g[2] .. ' setup'} end
    order[#order+1] = {'ball','Bouncing ball'}
  end
  for i,topic in ipairs(order) do
    if topic[1]==id then
      for offset=-1,1,2 do
        local dest = order[i+offset]
        if dest then
          local rel,label = offset<0 and 'prev' or 'next',offset<0 and 'Previous' or 'Next'
          links[#links+1] = ('<a rel="%s" href="%s.html">%s: %s</a>'):format(rel,dest[1],label,dest[2])
        end
      end
    end
  end
  return #links>0 and '<nav class="sequence" aria-label="Guide pages">' .. table.concat(links) .. '</nav>' or ''
end
local function page(id,title,body)
  local desc = attribute(assert(descriptions[id],id))
  local url = base .. id .. '.html'
  local navigation = nav(id,body)
  write(id .. '.html', table.concat({'<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">',
    '<title>',title,' · phase8</title><meta name="description" content="',desc,'"><link rel="canonical" href="',url,'">',
    '<meta property="og:type" content="website"><meta property="og:title" content="',attribute(title),' · phase8"><meta property="og:description" content="',desc,'"><meta property="og:url" content="',url,'"><meta property="og:image" content="',base,'phase8-lockup.png"><meta property="og:image:alt" content="phase8">',
    '<link rel="icon" href="lua_pico_8.png"><link rel="stylesheet" href="style.css"><script defer src="copy.js"></script>',
    id=='ball' and '<script defer src="ball.js"></script>' or '', '</head><body><a class="skip" href="#content">Skip to content</a>',
    '<header><a href="index.html"><img src="phase8-lockup.png" width="264" height="90" alt="phase8"></a><a href="',repo,'">GitHub repository</a></header>',
    '<div class="layout"><aside>',navigation,'</aside><details class="mobile-nav"><summary>Documentation menu</summary>',navigation,'</details>',
    '<main id="content"><h1>',title,'</h1>',body,sequence(id),'</main></div></body></html>\n'}))
end
require('site.guides')(page,source,shell,figure,raw,previews)
require('site.languages')(page,read,code,source,shell,json,escape,out,choices,figure,fold)
local tabs, panels = {}, {}
for _,g in ipairs(choices) do
  local id,name,file,website = table.unpack(g)
  local url = 'ball.html#' .. id
  local redirect_title = 'Bouncing ball in ' .. name
  write(id .. '.html','<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>' .. redirect_title .. ' · phase8</title><meta name="description" content="' .. descriptions.ball .. '"><link rel="canonical" href="' .. base .. 'ball.html"><meta property="og:title" content="' .. redirect_title .. '"><meta property="og:description" content="' .. descriptions.ball .. '"><meta property="og:url" content="' .. base .. url .. '"><meta property="og:type" content="website"><meta property="og:image" content="' .. base .. 'phase8-lockup.png"><meta property="og:image:alt" content="phase8"><meta http-equiv="refresh" content="0;url=' .. url .. '"></head><body><a href="' .. url .. '">' .. redirect_title .. '</a></body></html>\n')
  tabs[#tabs+1] = '<a href="#' .. id .. '">' .. name .. '</a>'
  local text = raw('examples/' .. id .. '/' .. file)
  local prefix = previews .. '/' .. id
  local before = assert(read(prefix .. '.tokens'):match('^%d+$'))
  local after = assert(read(prefix .. '.min.tokens'):match('^%d+$'))
  local count = before .. ' tokens unminified, ' .. after .. ' tokens minified'
  local content
  if id=='pico8' then
    content = source(assert(text:match('\n__lua__\n(.+)$'))) .. '<p>Native cartridge: ' .. count .. '. Press Ctrl+R in the PICO-8 editor to run.</p>'
  else
    content = figure(file,source(text,file)) .. shell('phase8 run ' .. file) .. '<p><a href="guide-' .. id .. '.html">' .. name .. ' setup and console API</a></p>'

    content = content .. fold('game.pico.lua (' .. count .. ')',source(raw(previews .. '/' .. id .. '.lua')))
  end
  panels[#panels+1] = '<section class="language" id="' .. id .. '"><h2><a href="' .. website .. '">' .. name .. '</a></h2>' .. content .. '</section>'
end
page('ball','Bouncing ball', [[<p>The ball moves two pixels per update and reverses direction 56 pixels from the center. phase8 translates <code>math.abs</code>, which measures that distance, to <code>abs</code>.</p><p>With your <a href="tools.html#player">player</a> and <a href="languages.html">language tools</a> installed, run the command under the source. Each section shows the token count before and after shrinko8 safe minification. Expand <code>game.pico.lua</code> to see the unminified compiler output.</p><nav class="choices" aria-label="Choose a language">]] .. table.concat(tabs,' ') .. '</nav><div class="languages">' .. table.concat(panels) .. '</div>')
