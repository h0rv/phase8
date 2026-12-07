x, dx = nil, nil

export _init = ->
  x, dx = 8, 2

export _update = ->
  x += dx
  dx = -dx if math.abs(x - 64) >= 56

export _draw = ->
  cls 1
  circfill x, 64, 3, 10
