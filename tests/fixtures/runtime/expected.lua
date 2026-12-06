local _m_game_score = (function()
  return function(base, ...)
    local args = pack(...)
    return base * 1000 + args[1] * 10 + args[2] + args.n
  end
end)()
local score = _m_game_score
local seed = 17
function _init()
  local t = {9, 7}
  add(t, flr(3.75), 2)
  printh(score(seed \ 4, t[1] ^^ t[2], t[3]))
  extcmd("shutdown")
end
