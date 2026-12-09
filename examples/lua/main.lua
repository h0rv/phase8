local x, dx

local function _init()
  x, dx = 8, 2
end

local function _update()
  x = x + dx
  if math.abs(x - 64) >= 56 then
    dx = -dx
  end
end

local function _draw()
  cls(1)
  circfill(x, 64, 3, 10)
end
