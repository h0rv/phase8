-- fennel-ls docset, not game code. Install as
-- ${XDG_DATA_HOME:-$HOME/.local/share}/fennel-ls/docsets/phase8.lua
-- and enable :libraries {:phase8 true} in flsproject.fnl.
local function constant(name, value)
   return {
      binding = 'button.' .. name,
      definition = value,
      metadata = {['fls/itemKind'] = 'Constant', ['fnl/docstring'] = 'Button ID ' .. value .. '.'},
   }
end

return {
   button = {
      binding = 'button',
      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Button IDs for btn and btnp.'},
      fields = {
         left = constant('left', 0),
         right = constant('right', 1),
         up = constant('up', 2),
         down = constant('down', 3),
         o = constant('o', 4),
         x = constant('x', 5),
      },
   },
}
