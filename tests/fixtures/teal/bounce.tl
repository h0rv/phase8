return function(x: number, dx: number): number
   local next_x = x + dx
   if next_x < 0 or next_x > 5 then
      return -dx
   end
   return dx
end
