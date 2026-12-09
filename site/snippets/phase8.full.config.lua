return {
  entry = "main.lua",

  -- File or directory
  output = "game.p8",
  -- output_dir = "dist",

  -- Keep assets from a cart
  -- cartridge = "base.p8",

  -- Import PNGs in list order
  assets = {
    -- {
    --   name = "hero",
    --   file = "hero.png",
    --   at = 16,
    --   replace = true,
    -- },
    -- {
    --   name = "tiles",
    --   file = "tiles.png",
    --   region = {0,0,32,16},
    --   tile = {16, 16},
    -- },
  },

  -- Module search paths
  paths = {},
  bundle = true,

  -- Compatibility helpers
  shims = false,

  -- Lowercase identifiers
  lowercase = false,

  -- Optional shrinko8 steps
  -- lint = true,
  -- minify = true,
  stats = false,

  -- Lint and minify
  -- processor = {
  --   preset = "shrinko8",
  -- },

  -- Or use your own command:
  -- processor = {
  --   command = "./minify",
  --   args = {
  --     "{input}",
  --     "-o", "{output}",
  --   },
  -- },

  -- Executable overrides
  tools = {
    -- shrinko8 = "shrinko8",
    -- player = "./play",

    -- Language compilers
    -- fennel = "fennel",
    -- tl = "tl",
    -- moonc = "moonc",
    -- yue = "yue",
    -- darklua = "darklua",
    -- tstl = "./bin/tstl",
  },
}
