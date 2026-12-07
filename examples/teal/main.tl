global cls: function(integer)
global circfill: function(integer, integer, integer, integer)

local x, dx: integer, integer

function _init()
   x, dx = 8, 2
end

function _update()
   x = x + dx
   if x >= 120 or x <= 8 then
      dx = -dx
   end
end

function _draw()
   cls(1)
   circfill(x, 64, 3, 10)
end
