local frames: integer

function _init()
   frames = 0
end

function _update()
   frames = (frames + 1) % 1800
end

function _draw()
   print(math.floor(frames / 30))
end
