x, dx = 8, 2

export _init = ->
  x, dx = 8, 2

export _update = ->
  x += dx
  dx = -dx if x >= 120 or x <= 8

export _draw = ->
  cls 1
  circfill x, 64, 3, 10
