-- These results deliberately differ from desktop Lua. Do not replace the
-- expected answers with ones computed by the host compiler.
function _init()
  printh(32767 + 1 == -32768)
  printh(1 >> 1 == 0.5)
  printh(-2 >> 1 == -1)
  printh(0x0.0001 / 2 == 0)
  printh(~0 == -0x0.0001)
  printh(0.00001525878906249 == 1.525878906249e-5)
  printh(0x0.0000ffffffffffff == 0x1.fffffffffffep-17)
  printh("♥" == "\u{2665}" and #[[♥]] == 3)
  extcmd("shutdown")
end
