#!/usr/bin/env lua
-- Usage: lua scripts/dev-reload.lua instrument CLEAN PRIVATE/dev00000001.p8
-- Only use a session-private directory as PRIVATE. Launch PICO-8 with that
-- directory as -root_path. Publish increasing generations; prune older files
-- once p8ack.txt contains the new basename. One publisher per session.
-- An acknowledgement means this version's Lua started, not that _init or
-- a frame completed. If the next version doesn't acknowledge, the watcher
-- should report it and offer to restart its own player with the clean cart.
-- A paused/crashed cart, a loop that never calls flip, replacing _draw after
-- startup, and carts that exceed limits with the extra code can miss reloads.
-- Relative includes, cart loads and file operations see the private cart root.
--
-- Reference: https://www.lexaloffle.com/dl/docs/pico-8_manual.txt
-- See Using an External Text Editor, LOAD and SERIAL. CTRL-R reads external
-- changes, not RUN alone. There is no documented -watch. On PICO-8 0.2.7
-- replacing the running cart with -watch did not start the new version.
-- Channel 0x806 read the initial byte from -i, and 0x807 wrote it to -o.
-- Appending to the regular input file after EOF did not deliver another byte.
-- https://github.com/jspicl/jspicl/blob/main/packages/docs/reference/cli.md
-- describes reserving cartdata slot 63. LS and LOAD leave every slot available.
local command, source, dest = table.unpack(arg)
local name = dest and dest:match('([^/]+)$')
assert(command == 'instrument' and source and name and not arg[4] and
  name:match('^dev%d%d%d%d%d%d%d%d%.p8$'),
  'usage: dev-reload.lua instrument CLEAN PRIVATE/dev00000001.p8')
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
local POLL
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
end
do
 local original=flip
 flip=function(...) POLL() return original(...) end
end
printh(%q,"p8ack.txt",true)
]=]):format(name, name):gsub('POLL', id .. '_poll')
-- Keep the user's chunk in its original scope: PICO-8 can see top-level
-- *local* callbacks. A do/end block around the cart would hide them.
local suffix = ([=[

do
 local draw=_draw
 _draw=function(...)
  POLL()
  if draw then return draw(...) end
 end
end
]=]):gsub('POLL', id .. '_poll')
local temp = dest .. '.publishing'
local output = assert(io.open(temp, 'wb'))
assert(output:write(cart:sub(1, start), prefix, code, suffix, cart:sub(finish)))
assert(output:close())
assert(os.rename(temp, dest))
