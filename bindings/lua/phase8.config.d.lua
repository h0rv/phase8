---@meta

---@class (exact) Phase8Asset
---@field name string Unique sprite name matching `[a-z][a-z0-9_]*`, not a Lua keyword.
---@field file string Source PNG path.
---@field region? [integer, integer, integer, integer] Source rectangle in pixels: nonnegative x and y, then positive width and height.
---@field tile? integer|[integer, integer] Positive tile size in pixels: a square side or {width, height}.
---@field at? integer First sprite index (0 to 255).
---@field replace? boolean Allow an occupied slot to be overwritten. Requires `at` when true.

---@class (exact) Phase8PresetProcessor
---@field preset 'shrinko8'
---@field args? string[] If supplied, must include standalone `{input}` and `{output}` arguments.

---@class (exact) Phase8CommandProcessor
---@field command string Executable name or path.
---@field args? string[] Defaults to `{'{input}', '{output}'}`. Both placeholders must be standalone arguments.

---@class (exact) Phase8Tools
---@field shrinko8? string
---@field player? string
---@field fennel? string
---@field tl? string
---@field moonc? string
---@field yue? string
---@field darklua? string
---@field tstl? string

---@class (exact) Phase8Config
---@field entry string Entry file. Relative paths start at the config directory.
---@field output? string Output .p8 path. Do not combine with `output_dir`.
---@field output_dir? string Write game.p8 in this directory.
---@field cartridge? string Base .p8 text cartridge supplying existing assets.
---@field assets? Phase8Asset[] PNG imports in allocation order.
---@field paths? string[] Extra module search paths.
---@field bundle? boolean Bundle modules (default true).
---@field shims? boolean Include compatibility helpers.
---@field lowercase? boolean Lowercase identifiers.
---@field stats? boolean Report cartridge statistics.
---@field lint? boolean Run shrinko8 lint. Only with implicit shrinko8 or the preset without `args`.
---@field minify? boolean Run shrinko8 safe minification. Same restrictions as `lint`.
---@field processor? 'none'|'shrinko8'|string|Phase8PresetProcessor|Phase8CommandProcessor A preset, executable name or path, or processor table.
---@field tools? Phase8Tools Executable names or paths.
