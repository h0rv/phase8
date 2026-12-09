(fn _init []
  (poke 0x5f2d 1))

(fn _draw []
  (cls 1)
  (local held (not= 0 (band (stat 34) 1)))
  (circfill (stat 32) (stat 33) 2 (if held 8 7)))
