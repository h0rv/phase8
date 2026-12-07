local x: number
local dx: number

function _init()
  x = 8
  dx = 2
end

function _update()
  x += dx
  if x >= 120 or x <= 8 then
    dx = -dx
  end
end

function _draw()
  cls(1)
  circfill(x, 64, 3, 10)
end
