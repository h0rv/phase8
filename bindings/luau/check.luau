--!strict
-- Checker fixture. Do not bundle this file into a cartridge.
local points = {{x = 3, y = 5}}
for point in all(points) do
    pset(point.x, point.y)
end
for i, point in inext, points do
    circfill(point.x, point.y, i, 8)
end
foreach(points, function(point) line(point.x, point.y) end)

local width: number = print("score", 4, 6, 7)
local mask: number = btn()
local pressed: boolean = btnp(button.right)
fset(2, fget(3))
fset(2, 0, fget(3, 0))
mapdraw()
tline(16)
local files: {string}? = dir()
local bytesA, bytesB = peek(0x4300, 2)
poke(0x4302, bytesA, bytesB)
menuitem(1, "clear", function() cls() end)
return width, mask, pressed, files
