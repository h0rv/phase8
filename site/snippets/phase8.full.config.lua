return {
  entry = "main.lua",

  -- File or directory
  output = "game.p8",
  -- output_dir = "dist",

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
    -- shrinko8 = "./shrinko8",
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
