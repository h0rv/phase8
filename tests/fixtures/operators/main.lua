-- Keep intermediates within the exact integer range of both runtimes.
-- Each line has an independent answer from the host's standard Lua VM.
function _init()
  for a = -5, 5 do
    for b = 1, 5 do
      printh((a + b * 2) // b)
      printh(a - -b // 2)
      printh(a ~ b & 3 | 8)
      printh(((a + 5) << 2) >> 2)
      printh(math.floor(-2 ^ 2 + (a + b) ^ 2))
      printh(math.floor(2 ^ 2 ^ 3))
      printh(a == b and 1 or 0)
      printh(math.max(a, math.min(b, 2, 4), -1))
    end
  end
  extcmd("shutdown")
end
