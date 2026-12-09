(local {: compile} (require :src.bundler))
(local {: convert} (require :src.importer))
(local usage
       "usage: phase8 <entry.lua> [-o <out.lua>] [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 <cart.p8|source.pico.lua> [-o <out.lua>]\n       phase8 --to-lua <source.lua> [-o <out.lua>]\n       phase8 init LANGUAGE\n       phase8 completions SHELL\n       phase8 editor\n       phase8 build\n       phase8 types\n       phase8 run [entry]\n       phase8 dev [--no-echo-print] [entry]")

(fn die [msg] (error (.. "phase8:1:1: error: " msg) 0))
(fn main [args]
  (var entry nil)
  (var output nil)
  (var reverse false)
  (var i 1)
  (local opts {:paths []})
  (while (<= i (length args))
    (let [a (. args i)]
      (case a
        (where (or "-o" "--path")) (do
                                     (set i (+ i 1))
                                     (let [v (. args i)]
                                       (when (or (not v)
                                                 (and (= (v:sub 1 1) "-")
                                                      (not (and (= a "-o")
                                                                (= v "-")))))
                                         (die (.. a " needs a path")))
                                       (if (= a "-o") (set output v)
                                           (table.insert opts.paths v))))
        "--to-lua" (set reverse true)
        "--shims" (set opts.shims true)
        "--lowercase" (set opts.lowercase true)
        "--no-bundle" (set opts.no_bundle true)
        _ (if (= (a:sub 1 1) "-") (die (.. "unknown option: " a))
              entry (die (.. "unexpected argument: " a))
              (set entry a))))
    (set i (+ i 1)))
  (when (not entry) (die usage))
  (local path (entry:lower))
  (when (or (path:match "%.p8$") (path:match "%.pico%.lua$")
            (path:match "%.png$"))
    (set reverse true))
  (when (and reverse (or (> (length opts.paths) 0) opts.shims opts.lowercase
                         opts.no_bundle))
    (die "--path, --shims, --lowercase and --no-bundle apply only when compiling to PICO-8"))
  (when (= output entry) (die "input and output must be different files"))
  (local (code warnings) (if reverse (convert entry) (compile entry opts)))
  (each [_ msg (ipairs warnings)] (io.stderr:write msg "\n"))
  (if (or (not output) (= output "-"))
      (let [(ok err) (io.stdout:write code)] (when (not ok) (die err)))
      (let [(f err) (io.open output :wb)]
        (when (not f) (die err))
        (let [(ok write-err) (f:write code)
              (closed close-err) (f:close)]
          (when (not (and ok closed)) (die (or write-err close-err)))))))

;; Embed the console inventory so an installed rock needs no checkout at runtime.
(macro console-globals []
  (with-open [f (assert (io.open "bindings/api.txt"))]
    (table.concat (icollect [line (f:lines)] (line:match "^[%a_][%w_]*$")) " ")))

(fn render-sprite-types [editor?]
  (local input (assert (io.popen "phase8-run --type-fields" :r)))
  (local lang (input:read :l))
  (local fields (icollect [line (input:lines)]
                  (let [(name shape) (line:match "^([a-z][a-z0-9_]*) (%a+)$")]
                    [name (= shape :array)])))
  (local (ok _ status) (input:close))
  (when (not ok) (os.exit (or status 1)))
  (when editor? (print lang))
  (if (= lang :fnl)
      (print (.. "{:extra-globals \"button screen palette " (console-globals)
                 (if (> (length fields) 0) " sprites" "") "\"}"))
      (> (length fields) 0)
      (let [lua? (or (= lang :lua) (= lang :moon) (= lang :yue))]
        (when (or (= lang :moon) (= lang :yue))
          (io.stderr:write "LuaLS declarations for the generated Lua, not the source language.\n"))
        (print (case lang
                 :ts "declare const sprites: {"
                 :tl "local record Phase8Sprites"
                 :luau "declare sprites: {"
                 _ "---@meta\n\n---@class (exact) Phase8Sprites"))
        (each [_ [name tiled?] (ipairs fields)]
          (local t (if (not tiled?) "number"
                       (or (= lang :tl) (= lang :luau)) "{number}"
                       "number[]"))
          (print (if lua? (.. "---@field " name " " t)
                     (.. "  " name ": " t (case lang :ts ";" :luau "," _ "")))))
        (print (case lang
                 :tl "end\nglobal sprites: Phase8Sprites"
                 :ts "};"
                 :luau "}"
                 _ "---@type Phase8Sprites\nsprites = nil")))))

(if (and (= 2 (length arg)) (= (. arg 1) :--project-resource))
    (let [data (. (require :src.resources) (. arg 2))]
      (when (not data) (os.exit 1))
      (assert (io.write data)))
    (= (. arg 1) :completions)
    (let [shell (. arg 2)
          file (case shell :bash "completions/phase8.bash" :zsh "completions/_phase8"
                 :fish "completions/phase8.fish")
          help "Usage: phase8 completions bash|zsh|fish"]
      (if (and (= (length arg) 2) file)
          (assert (io.write (. (require :src.resources) file)))
          (and (= (length arg) 2) (or (= shell :-h) (= shell :--help)))
          (print help)
          (do
            (io.stderr:write help "\n")
            (os.exit 2))))
    (or (= (. arg 1) :init) (= (. arg 1) :editor))
    (let [init? (= (. arg 1) :init)
          language (. arg 2)
          help (if init?
                   "Usage: phase8 init LANGUAGE (lua, pico8, teal, fennel, moonscript, yuescript, typescript, luau)"
                   "Usage: phase8 editor")]
      (if (and (= (length arg) 2) (or (= language "-h") (= language "--help")))
          (print help)
          (and init? (= (length arg) 2) (language:match "^[a-z0-9]+$"))
          (let [(ok _ status) (os.execute (.. "phase8-project init " language))]
            (os.exit (if ok 0 (or status 1))))
          (and (not init?) (= (length arg) 1))
          (let [(ok _ status) (os.execute "phase8-project editor")]
            (os.exit (if ok 0 (or status 1))))
          (do
            (io.stderr:write help "\n")
            (os.exit 2))))
    (and (= 2 (length arg)) (= (. arg 1) :--native-probe))
    (let [(ok result) (pcall (. (require :src.native) :probe) (. arg 2))]
      (if ok (io.write result) (do
                                 (io.stderr:write result "\n")
                                 (os.exit 1))))
    (and (= 1 (length arg))
         (or (= (. arg 1) :types) (= (. arg 1) :--editor-types)))
    (render-sprite-types (= (. arg 1) :--editor-types))
    (and (= 1 (length arg)) (or (= (. arg 1) "--help") (= (. arg 1) "-h")))
    (print usage)
    (and (= 2 (length arg)) (or (= (. arg 2) :--help) (= (. arg 2) :-h))
         (or (= (. arg 1) :run) (= (. arg 1) :build) (= (. arg 1) :types)))
    (print (.. "Usage: phase8 " (. arg 1) (if (= (. arg 1) :run) " [entry]" "")))
    (or (= (. arg 1) :run) (= (. arg 1) :build) (= (. arg 1) :dev)
        (= (. arg 1) :types))
    (let [command (if (= (. arg 1) :dev)
                      (.. "exec phase8-dev "
                          (table.concat (icollect [i a (ipairs arg)]
                                          (when (> i 1)
                                            (.. "'" (a:gsub "'" "'\\''") "'")))
                                        " "))
                      (= (length arg) 1)
                      (.. "phase8-run --project " (. arg 1))
                      (and (= (. arg 1) :run) (= (length arg) 2))
                      (.. "phase8-run '" (string.gsub (. arg 2) "'" "'\\''")
                          "'"))]
      (when (not command) (io.stderr:write usage "\n") (os.exit 2))
      (let [(ok _ status) (os.execute command)]
        (os.exit (if ok 0 (or status 1)))))
    (let [(ok err) (pcall main arg)]
      (when (not ok) (io.stderr:write (tostring err) "\n") (os.exit 1))))
