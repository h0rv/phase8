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

local palette = {}
local colors = {
   'black', 'dark_blue', 'dark_purple', 'dark_green', 'brown', 'dark_gray', 'light_gray', 'white',
   'red', 'orange', 'yellow', 'green', 'blue', 'lavender', 'pink', 'peach',
}
for index = 1, #colors do
   local name = colors[index]
   palette[name] = constant('palette.' .. name, index - 1, 'Color index ' .. (index - 1) .. '.')
end

return {
   palette = {
      binding = 'palette',
      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Default PICO-8 colors.'},
      fields = palette,
   },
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
