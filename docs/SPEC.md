**Build the transpiler in Fennel.** No blockers—Fennel's `match` makes AST transforms much cleaner than Lua or Teal, it compiles to a single zero-dependency Lua script (easy bootstrap), and it does not restrict your game language: you still get **typed PICO-8 dev** by writing games in **Teal** (`tl gen --gen-target 5.3 --gen-compat off`) and piping the output into this tool.

---

## Agent Implementation Spec: `phase8` (v1)

### 1. Goal & Architecture

Build a standalone CLI transpiler and static `require()` bundler in **Fennel** targeting **PICO-8 Lua (0.2.6+)**.

* **Inputs:** Lua 5.1–5.5 source (hand-written or emitted by Fennel, Teal, MoonScript).
* **Outputs:** Clean, valid PICO-8 Lua. Leave minification, constant folding, and `.p8`/`.p8.png` packaging to `shrinko8` downstream.
* **Dependencies:** Zero C/native dependencies (no `lpeg`). Implement a hand-written lexer + recursive-descent/Pratt parser in Fennel.
* **Host & Bootstrap:** Develop with `fennel` on Lua 5.4/5.5; compile to a single standalone `dist/phase8.lua` executable under plain `lua`.

```text
mise.toml         # Pinned development tools and project tasks
mise.lock         # Resolved tool downloads and checksums
src/
  lexer.fnl       # Lua 5.1-5.5 tokenizer with file:line:col spans
  parser.fnl      # Recursive-descent + Pratt parser -> typed-tag AST
  literals.fnl    # String byte preservation and fixed-point literal emission
  bundler.fnl     # Static require() graph, cycle check, closure wrapping
  transform.fnl   # AST lowering, stdlib rewrites, diagnostics, optional shims
  codegen.fnl     # PICO-8 Lua emitter (safe precedence, `--` comments only)
  cli.fnl         # Entry point & argument parsing
tests/
  unit/           # Lexer, parser, transform, bundler tests
  fixtures/       # Multi-file Lua, Fennel, Teal, and MoonScript E2E projects
  run.fnl         # Unit suite entry point
  e2e.sh          # Frontend, cart and standalone verification
  fake08.sh       # Headless replay of packaged carts in FAKE-08
dist/
  phase8.lua      # Bootstrapped standalone build

```

See [the AST reference](ast.md) for the node layout shared by the parser and the transform pass. Run `mise run check` for formatting, lint, unit tests, and a check that the standalone build is up to date. Run `mise run e2e` for the remaining verification tiers. `mise run fake08` adds input and video checks against a packaged game. See [the test guide](../tests/README.md) for the example projects and [compatibility notes](compatibility.md) for measured limits and cases where the specified native rewrites differ from desktop Lua.

### 2. CLI Contract

```text
phase8 <entry.lua> -o <out.lua> [options]

Options:
  --path <dir>      Additional module search root (repeatable; default: entry dir)
  --shims           Inject tree-shaken polyfills for supported missing helpers
  --lowercase       Deterministically lowercase identifiers (with collision suffixing)
  --no-bundle       Transpile single file without resolving require()

```

* Exit `0` on success; print `file:line:col: error: <msg>` to `stderr` and exit `1` on any compile error.
* Print non-fatal warnings (`file:line:col: warning: <msg>`) to `stderr`.

### 3. Input Grammar Support (Lua 5.1–5.5 Superset)

Must parse all standard Lua 5.1–5.5 syntax, including:

* **5.3:** Floor division (`//`), bitwise operators (`&`, `|`, unary/binary `~`, `<<`, `>>`), hex floats.
* **5.4:** Postfix attributes (`local x <const> = 1`, `local f <close> = ...`).
* **5.5:** Prefix attributes (`local <const> a, b = 1, 2`), `global` declarations (`global x = 1`, `global *`), and named vararg parameters (`function f(a, ...args)`).

### 4. Static `require()` Bundler

1. Resolve string-literal `require("a.b")` calls statically against `--path` and entry directory (`a/b.lua`, `a/b/init.lua`). Hard-error on dynamic `require(expr)`, missing modules, or circular imports.
2. Emit each required module once in topological order, wrapped in an IIFE closure:
```lua
local _m_a_b = (function()
  -- transformed module body (top-level `return` works natively)
end)()

```


*(Closure wrapping isolates scopes so large multi-file projects do not hit PICO-8's ~150 top-level local limit.)*
3. Replace every `require("a.b")` expression with `_m_a_b`.
4. Emit the entry chunk at top level so PICO-8 hooks (`_init`, `_update`, `_draw`) remain global. If the entry chunk ends with a trailing top-level `return`, strip it with a warning; hard-error on non-trailing top-level `return` in the entry chunk.

### 5. AST Lowering & Rewrite Rules

| Input Construct | PICO-8 Output / Action | Notes |
| --- | --- | --- |
| `a // b` | `a \ b` | Required (`//` starts a comment in PICO-8). |
| binary `a ~ b` | `a ^^ b` | Unambiguous XOR across all PICO-8 versions. |
| `local x <const>` / `local <const> x` | `local x` | Strip `<const>` attribute. |
| `<close>` attribute | **Hard error** | No to-be-closed variable support in PICO-8. |
| `global x = e` / `global x` / `global *` | `x = e` / strip | Keep assignment initializers; drop bare declarations. |
| `function f(a, ...args)` | `function f(a, ...) local args = pack(...)` | PICO-8's native `pack` populates `.n`. |
| `math.floor`, `math.ceil`, `math.abs`, `math.sqrt` | `flr`, `ceil`, `abs`, `sqrt` | Zero-cost 1:1 native mappings. |
| `math.min(a, b)` / `math.max(a, b)` | `min(a, b)` / `max(a, b)` | Fold 3+ args left-associatively: `min(min(a, b), c)`. |
| `table.unpack(...)`, `table.pack(...)` | `unpack(...)`, `pack(...)` | Native PICO-8 globals. |
| `table.insert(t, v)` | `add(t, v)` | Native append. |
| `table.insert(t, i, v)` | `add(t, v, i)` | Note swapped arg order in PICO-8. |
| `table.remove(t [, i])` | `deli(t [, i])` | Native index delete. |
| `table.create(...)` (Lua 5.5) | `{}` | Discard capacity hints. |
| `tostring`, `tonumber` | `tostr`, `tonum` | Zero-cost native rewrites. |
| `string.sub`, `string.byte`, `string.char` | `sub`, `ord`, `chr` | Zero-cost native rewrites. |
| `table.concat` | **Error** (or tiny shim with `--shims`) | Tree-shake shim; emit only if referenced. |
| `_G`, `io.*`, `os.*`, `debug.*`, `package.*`, `bit32.*`, `utf8.*`, `pcall`, `xpcall`, `dofile`, `loadfile`, `loadstring`, `string.match`/`gsub`/`find`/`gmatch`/`format` | **Hard error** | Fail fast with `file:line:col` message. |
| Numeric literal outside `-32768..32767.99998`, or `math.sin`/`cos`/`atan` | **Warning** | Flag 16.16 fixed-point overflow and radian-vs-turn traps. |

*(Only rewrite unqualified/global stdlib calls; do not rewrite shadowed local variables like `local math = ...`.)*

### 6. Implementation, Test & E2E Verification Checklist

The agent must execute and pass all five verification tiers before marking the task complete:

1. **Unit suite (`fennel tests/run.fnl`):**
* Lexer/parser coverage for every Lua 5.1–5.5 construct and operator precedence edge case.
* Every rewrite row in Section 5, including shadowed-local non-rewriting and 3-arg `math.min`/`table.insert`.
* Error diagnostics (`file:line:col`) for disallowed APIs, `<close>`, dynamic `require()`, and circular imports.


2. **Multi-frontend compilation E2E:**
* Compile real multi-file fixtures from **Teal** (`tl gen --gen-target 5.3 --gen-compat off`), **Fennel** (`fennel --compile`), and **plain Lua 5.5** through `phase8` (add a MoonScript fixture if `moonc` is installed).
* Include a stress fixture with more than 160 `local` variables spread across 4+ required modules to verify closure scoping avoids the 150 top-level local ceiling.


3. **Real PICO-8 syntax, lint & packaging check (`shrinko8`):**
* Run `python shrinko8.py <out.lua> <out.p8> --lint --count --minify-safe-only` on every E2E fixture output.
* Assert exit code `0`, zero lint errors (no undefined globals/syntax errors), and token count well under 8,192.


4. **Runtime execution E2E:**
* Write a test fixture whose `_init()` computes values using `//`, `~`, `table.insert`, `math.floor`, `require()`, and Lua 5.5 named varargs, then logs results via `printh(...)` and exits.
* If `pico8` is on `PATH`, run `pico8 -x <out.p8>` and assert exact `stdout`. If `pico8` is unavailable in the environment, run the fixture through `z8lua` (if installed) or document the fallback alongside passing `shrinko8 --lint` + golden output diffs.


5. **Bootstrap verification:**
* Compile `src/cli.fnl` into standalone `dist/phase8.lua` via `fennel --compile` (with `--require-as-include`).
* Re-run Tiers 2–4 invoking `lua dist/phase8.lua` directly with no Fennel runtime on `LUA_PATH`.

