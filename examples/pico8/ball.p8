pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
local x,dx

function _init()
  x,dx=8,2
end

function _update()
  x+=dx
  if x>=120 or x<=8 then
    dx=-dx
  end
end

function _draw()
  cls(1)
  circfill(x,64,3,10)
end
