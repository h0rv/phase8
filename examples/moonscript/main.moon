frames = 0

export _init = ->
  frames = 0

export _update = ->
  frames = (frames + 1) % 1800

export _draw = ->
  print math.floor(frames / 30)
