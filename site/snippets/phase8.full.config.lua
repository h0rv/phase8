-- Save as phase8.config.lua. Relative paths start in this file's directory.
return {
  -- Project files. Only entry is required.
  entry = "main.lua",
  output = "game.p8", -- Must end in .p8. Comment out before using output_dir.
  -- output_dir = "dist", -- Writes dist/game.p8 instead.

  -- Compiler options. Leave these at their defaults for native .pico.lua entries.
  paths = {},        -- Extra require directories, e.g. { "lib", "vendor" }, in search order.
  bundle = true,     -- Include modules loaded with require.
  shims = false,     -- Enable helpers for calls such as table.concat.
  lowercase = false, -- Lowercase identifiers and resolve name collisions.

  -- Processing is off by default. With no processor, set either flag to true
  -- to run just the requested shrinko8 steps. The explicit preset defaults to both.
  -- lint = false,   -- Controls --lint.
  -- minify = false, -- Controls --minify-safe-only.
  stats = false,     -- Report lines and token counts. Uses shrinko8 even without processing.

  -- Choose at most one processor line. In a table, use either preset or command.
  -- processor = { preset = "shrinko8" }, -- Lint, then safely minify the generated Lua.
  -- processor = { command = "./tools/process-lua" }, -- Takes two paths: Lua to read, then Lua to write.

  -- args replaces all arguments. Use a dense list of literal strings (no shell expansion).
  -- Both placeholders must be separate items. Omit lint and minify with args,
  -- a custom command, or "none", even if the flags would be false.
  -- processor = { preset = "shrinko8", args = { "--lint", "{input}", "{output}" } },
  -- processor = { command = "./tools/process-lua", args = { "{input}", "-o", "{output}" } },

  -- Short forms for the same processor setting:
  -- processor = "shrinko8",             -- Same preset as above.
  -- processor = "none",                 -- Explicitly skip processing.
  -- processor = "./tools/process-lua",  -- Any other string names one executable.

  -- Tool overrides take one executable, not a shell command. Bare names use PATH.
  tools = {
    -- These compilers default to the matching executable name on PATH.
    -- fennel = "./tools/fennel",
    -- tl = "./tools/tl",
    -- moonc = "./tools/moonc",
    -- yue = "./tools/yue",
    -- darklua = "./tools/darklua",

    -- Without an override, search from the entry directory up to the filesystem root
    -- for node_modules/.bin/tstl, including workspace hoists. No global PATH fallback.
    -- tstl = "./tools/tstl",

    -- By default use shrinko8 on PATH, or run it through uv if not installed.
    -- shrinko8 = "./tools/shrinko8",

    -- Player order: PHASE8_PLAYER, PICO8, FAKE08 (environment), then this override,
    -- then pico8 or FAKE08 on PATH. Only PICO8 and discovered pico8 get -run before the cart path.
    -- player = "./tools/play-cart",
  },
}
