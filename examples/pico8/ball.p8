pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
local x,dx

function _init()
  x,dx=8,2
end

function _update()
  x+=dx
  if abs(x-64)>=56 then
    dx=-dx
  end
end

function _draw()
  cls(1)
  circfill(x,64,3,10)
end
