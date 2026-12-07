local cells = {10}
local calls = ""
local function base()
  calls = calls .. "b"
  return cells
end
local function key()
  calls = calls .. "k"
  return 1
end
local function rhs()
  calls = calls .. "r"
  return 4
end
base()[key()] += rhs()
?calls
?cells[1]

local n = 0
while (n < 3) n += 1
if (n != 2) n *= 4
if (n != 12) n = 0
?n
?5 ^^ 3
?-7 \ 2
-- if (x != y) a[b()] += 1
-- ?#include "not-a-file.lua"
?"if (x != y) a[b()] += 1; ? 5 ^^ 3"
?'#include "not-a-file.lua"'
