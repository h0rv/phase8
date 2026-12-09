#!/usr/bin/env lua
-- Usage: lua scripts/dev-reload.lua instrument CLEAN PRIVATE/dev00000001.p8
-- Only use a session-private directory as PRIVATE. Launch PICO-8 with that
-- directory as -root_path. Publish increasing generations; prune older files
-- once p8ack.txt contains the new basename. One publisher per session.
-- An acknowledgement means this version's Lua started, not that _init or
-- a frame completed.
-- A paused/crashed cart, a loop that never calls flip, replacing _draw after
-- startup, and carts that exceed limits with the extra code can miss reloads.
-- Only installed callbacks run in a reporting coroutine. Top-level failures,
-- explicit stop(), and callbacks installed later are not intercepted. Traces
-- use PICO-8's generated chunk lines, not original project source lines.
-- Relative includes, cart loads and file operations see the private cart root.
local command, source, dest, option = table.unpack(arg)
local name = dest and dest:match('([^/]+)$')
assert(command == 'instrument' and source and name and not arg[5] and
  (option == nil or option == '--echo-print') and name:match('^dev%d%d%d%d%d%d%d%d%.p8$'),
  'usage: dev-reload.lua instrument CLEAN PRIVATE/dev00000001.p8 [--echo-print]')
local input = assert(io.open(source, 'rb'))
local cart = assert(input:read('*a'))
assert(input:close())
local existing = io.open(dest, 'rb')
if existing then existing:close(); error('refusing to overwrite an existing generation') end
local _, start = cart:find('\n__lua__\r?\n')
assert(start, 'expected a text cartridge with a __lua__ section')
local finish = cart:find('\n__[%w_]+__\r?\n', start) or (#cart + 1)
local code = cart:sub(start + 1, finish - 1)
-- Avoid colliding with project names, even if the cart declares locals with
-- the same names as PICO-8 APIs. The injected helpers live in lexical scope.
local id = '__phase8'
while code:find(id, 1, true) do id = id .. '_' end
local prefix = ([=[
local POLL,WRAP
do
 local current=%q
 local count=0
 local list,items,open,part=ls,all,load,sub
 function POLL()
  count+=1
  if count<12 then return end
  count=0
  local newest=current
  for n in items(list()) do
   if #n==14 and part(n,1,3)=="dev" and part(n,12)==".p8" and n>newest then newest=n end
  end
  if newest!=current then open(newest) end
 end
 local create,resume,status,suspend=cocreate,coresume,costatus,yield
 local stack,write,str,fail=trace,printh,tostr,assert
 local function step(co,label,ok,...)
  if not ok then
   local msg=str(...)
   write(current.." "..label..": "..msg.."\n"..stack(co),"p8error.txt",true)
   fail(false,msg)
  end
  if status(co)=="dead" then return ... end
  return step(co,label,resume(co,suspend(...)))
 end
 function WRAP(cb,label)
  return function(...)
   if label=="_draw" then POLL() end
   if not cb then return end
   local co=create(cb)
   return step(co,label,resume(co,...))
  end
 end
end
do
 local original=flip
 flip=function(...) POLL() return original(...) end
end
printh(%q,"p8ack.txt",true)
]=]):format(name, name):gsub('POLL', id .. '_poll'):gsub('WRAP', id .. '_wrap')
if option == '--echo-print' then
  prefix = prefix .. [[do
 local draw,echo=print,printh
 print=function(...) echo((...)) return draw(...) end
end
]]
end
-- Keep the user's chunk in its original scope: PICO-8 can see top-level
-- *local* callbacks. A do/end block around the cart would hide them.
local suffix = ([=[

if _init then _init=WRAP(_init,"_init") end
if _update then _update=WRAP(_update,"_update") end
if _update60 then _update60=WRAP(_update60,"_update60") end
_draw=WRAP(_draw,"_draw")
]=]):gsub('WRAP', id .. '_wrap')
local temp = dest .. '.publishing'
local output = assert(io.open(temp, 'wb'))
assert(output:write(cart:sub(1, start), prefix, code, suffix, cart:sub(finish)))
assert(output:close())
assert(os.rename(temp, dest))
