local score = require("game.score")
local <const> seed = 17

function _init()
  local t = {9, 7}
  table.insert(t, 2, math.floor(3.75))
  printh(score(seed // 4, t[1] ~ t[2], t[3]))
  extcmd("shutdown")
end
