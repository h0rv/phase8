-- Beacon run. Follow the gold beacon with the left and right buttons.
local steer = require("steer")
local x, beacon, score

function _init()
  x, beacon, score = 32, 48, 0
end

function _update60()
  x = steer(x, btn(0), btn(1))
  if x == beacon then
    score = score + 1
    beacon = (beacon + 48) % 128
  end
end

function _draw()
  cls(1)
  print("beacon run", 4, 4, 7)
  print("left/right: chase the gold", 4, 14, 6)
  print("score: " .. score, 4, 24, 7)
  rectfill(0, 68, 127, 69, 5)
  rectfill(beacon, 62, beacon + 3, 66, 10)
  rectfill(x, 62, x + 3, 66, 12)
  if score > 0 then
    rectfill(4, 34, 3 + score, 35, 11)
  end
end
