-- Check the packaged cart's draw calls independently of the example sources.
local x, cleared
cls = function(color) assert(color == 1); cleared = true end
circfill = function(cx, cy, radius, color)
  assert(cleared and cy == 64 and radius == 3 and color == 10)
  x = cx
end
dofile(arg[1])
_init()
for frame = 0, 224 do
  x, cleared = nil, false
  _draw()
  assert(x == 120 - abs(112 - 2 * (frame % 112)), 'wrong x at frame ' .. frame)
  _update()
end
_init()
x, cleared = nil, false
_draw()
assert(x == 8, 'ball did not reset')
