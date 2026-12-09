local x, dx

_init = ->
  x, dx = 8, 2

_update = ->
  x += dx
  dx = -dx if math.abs(x - 64) >= 56

_draw = ->
  cls palette.dark_blue
  circfill x, 64, 3, palette.yellow
