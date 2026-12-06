local bounce = require("bounce")
local x, dx = 0, 0

function _init()
   x, dx = 1, 2
end

function _update()
   dx = bounce(x, dx)
   x = x + dx
end

function _draw()
   print(x)
end
