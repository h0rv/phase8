(local {: compile} (require :src.bundler))
(local {: convert} (require :src.importer))
(local usage
       "usage: phase8 <entry.lua> [-o <out.lua>] [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 <cart.p8|source.pico.lua> [-o <out.lua>]\n       phase8 --to-lua <source.lua> [-o <out.lua>]\n       phase8 build\n       phase8 run [entry]\n       phase8 dev [entry]")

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

(if (and (= 1 (length arg)) (or (= (. arg 1) "--help") (= (. arg 1) "-h")))
    (print usage)
    (and (= 2 (length arg)) (or (= (. arg 2) :--help) (= (. arg 2) :-h))
         (or (= (. arg 1) :run) (= (. arg 1) :build) (= (. arg 1) :dev)))
    (print (.. "Usage: phase8 " (. arg 1)
               (if (= (. arg 1) :build) "" " [entry]")))
    (or (= (. arg 1) :run) (= (. arg 1) :build) (= (. arg 1) :dev))
    (let [command (if (= (. arg 1) :dev)
                      (case (length arg)
                        1 "exec phase8-dev"
                        2 (.. "exec phase8-dev '"
                              (string.gsub (. arg 2) "'" "'\\''") "'"))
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
