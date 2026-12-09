#!/usr/bin/env lua
-- Assemble text cartridges without parsing or re-encoding their asset data.
local function read(path)
  local f = assert(io.open(path, 'rb'))
  local data = assert(f:read('a'))
  assert(f:close())
  return data
end

local function sections(bytes, path)
  if not bytes:match('^pico%-8 cartridge //') then error(path .. ': not a PICO-8 text cartridge', 0) end
  local found, start = {}, 1
  while start <= #bytes do
    local nl = bytes:find('\n', start, true) or #bytes + 1
    local name = bytes:sub(start, nl - 1):match('^__([%w_:%.%-]+)__[ \t]*\r?$')
    if name then
      found[#found + 1] = {name=name, first=start, body=nl+1}
    end
    start = nl + 1
  end
  return found
end

local function newline(data)
  return (data == '' or data:sub(-1) == '\n') and '' or '\n'
end

local function main(action, base, code, graphics, dest)
  local bytes = base ~= '' and read(base) or 'pico-8 cartridge // http://www.pico-8.com\nversion 42\n'
  local parts = sections(bytes, base)
  local replace = {}; local out = {}
  if action == 'assemble' then
    replace.lua = read(code)
    if graphics ~= '' then replace.gfx = read(graphics) end
    local header = bytes:sub(1, parts[1] and parts[1].first-1 or #bytes)
    out = {header, newline(header)}
  elseif action ~= 'extract' then error('unknown cartridge action: ' .. action, 0) end
  local seen = {}
  for i, part in ipairs(parts) do
    local last = (parts[i+1] and parts[i+1].first or #bytes+1) - 1
    if seen[part.name] and (part.name == 'lua' or part.name == 'gfx') then
      error(base .. ': duplicate __' .. part.name .. '__ section', 0)
    end
    seen[part.name] = i
    if action == 'extract' then
      if part.name == 'lua' then out[1] = bytes:sub(part.body, last) end
    elseif replace[part.name] then
      local data = replace[part.name]
      out[#out+1] = '__' .. part.name .. '__\n' .. data .. newline(data)
    else
      out[#out+1] = bytes:sub(part.first, last)
    end
  end
  if action == 'assemble' then
    if not seen.lua then table.insert(out, 3, '__lua__\n' .. replace.lua .. newline(replace.lua)) end
    if replace.gfx and not seen.gfx then
      table.insert(out, 3 + (seen.lua or 1), '__gfx__\n' .. replace.gfx .. newline(replace.gfx))
    end
  end
  local f = assert(io.open(action == 'extract' and code or dest, 'wb'))
  assert(f:write(table.concat(out))); assert(f:close())
end

local ok, message = pcall(main, table.unpack(arg))
if not ok then io.stderr:write('phase8: ', tostring(message), '\n'); os.exit(1) end
