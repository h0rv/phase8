(x, dx) ->
  next_x = x + dx
  if next_x < 0 or next_x > 5 then -dx else dx
