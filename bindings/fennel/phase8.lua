-- fennel-ls docset, not game code. Install as
-- ${XDG_DATA_HOME:-$HOME/.local/share}/fennel-ls/docsets/phase8.lua
-- and enable :libraries {:phase8 true} in flsproject.fnl.
local function constant(binding, value, doc)
   return {
      binding = binding,
      definition = value,
      metadata = {['fls/itemKind'] = 'Constant', ['fnl/docstring'] = doc},
   }
end

local function button(name, value)
   return constant('button.' .. name, value, 'Button ID ' .. value .. '.')
end

return {
   screen = {
      binding = 'screen',
      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Screen dimensions in pixels.'},
      fields = {
         width = constant('screen.width', 128, 'Screen width in pixels.'),
         height = constant('screen.height', 128, 'Screen height in pixels.'),
      },
   },
   button = {
      binding = 'button',
      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Button IDs for btn and btnp.'},
      fields = {
         left = button('left', 0),
         right = button('right', 1),
         up = button('up', 2),
         down = button('down', 3),
         o = button('o', 4),
         x = button('x', 5),
      },
   },
}
