-- z8lua supplies PICO-8 arithmetic but not the console's host functions.
pack = table.pack
function add(t, value, index)
  if index == nil then table.insert(t, value) else table.insert(t, index, value) end
  return value
end
printh = print
local stopped = false
function extcmd(cmd)
  assert(cmd == "shutdown")
  stopped = true
end
dofile(arg[1])
_init()
assert(stopped, "_init did not request shutdown")
