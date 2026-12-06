local <const> speed = 8 // 2
return function(x, left, right)
  if left then x = x - speed end
  if right then x = x + speed end
  return math.max(0, math.min(124, x))
end
