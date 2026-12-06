bounce = require "bounce"
x, dx = 0, 0
export _init = ->
  x, dx = 1, 2
export _update = ->
  dx = bounce x, dx
  x += dx
export _draw = -> print x
