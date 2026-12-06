-- Run the same frames for every frontend, including a restart after both bounces.
dofile(arg[1])
_init()
_draw()
for frame = 1, 5 do
  _update()
  _draw()
end
_init()
_draw()
