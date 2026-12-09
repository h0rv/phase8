local chest_sfx = 0
local win_pattern = 0
local x, y, found, chests

local function _init()
  x, y, found = 0, 4, 0
  chests = {{x=5, y=4}, {x=1, y=2}, {x=6, y=0}}
end

local function _update()
  if found == #chests then
    if btnp(4) then
      music(-1)
      _init()
    end
    return
  end

  if btnp(0) and x > 0 then x = x - 1 end
  if btnp(1) and x < 7 then x = x + 1 end
  if btnp(2) and y > 0 then y = y - 1 end
  if btnp(3) and y < 5 then y = y + 1 end

  for i = 1, #chests do
    local chest = chests[i]
    if not chest.open and x == chest.x and y == chest.y then
      chest.open = true
      found = found + 1
      if found == #chests then
        music(win_pattern)
      else
        sfx(chest_sfx)
      end
    end
  end
end

local function _draw()
  cls(1)
  print("treasure hunt", 2, 4, 7)
  print(found.."/3", 111, 4, 10)
  for i = 1, #chests do
    local chest = chests[i]
    local sprite = chest.open and sprites.tiles[1] or sprites.tiles[2]
    spr(sprite, chest.x * 16, 16 + chest.y * 16, 2, 2)
  end
  spr(sprites.hero, x * 16, 16 + y * 16, 2, 2)
  if found == #chests then
    print("all found! press o to replay", 2, 118, 10)
  else
    print("arrows: walk to each chest", 2, 118, 6)
  end
end
