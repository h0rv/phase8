-- Run the packaged starter through one minute, then simulate a restart.
local displayed
print = function(seconds) displayed = seconds end
dofile(arg[1])
_init()
for frame = 0, 1830 do
  _draw()
  assert(displayed == flr((frame % 1800) / 30), 'wrong time at frame ' .. frame)
  _update()
end
_init()
_draw()
assert(displayed == 0, 'clock did not reset')
