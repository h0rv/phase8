(local {: compile} (require :src.bundler))
(local usage
       "usage: phase8 <entry.lua> -o <out.lua> [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 run <entry>")

(fn die [msg] (error (.. "phase8:1:1: error: " msg) 0))
(fn main [args]
  (var entry nil)
  (var output nil)
  (var i 1)
  (local opts {:paths []})
  (while (<= i (length args))
    (let [a (. args i)]
      (case a
        (where (or "-o" "--path")) (do
                                     (set i (+ i 1))
                                     (let [v (. args i)]
                                       (when (or (not v) (= (v:sub 1 1) "-"))
                                         (die (.. a " needs a path")))
                                       (if (= a "-o") (set output v)
                                           (table.insert opts.paths v))))
        "--shims" (set opts.shims true)
        "--lowercase" (set opts.lowercase true)
        "--no-bundle" (set opts.no_bundle true)
        _ (if (= (a:sub 1 1) "-") (die (.. "unknown option: " a))
              entry (die (.. "unexpected argument: " a))
              (set entry a))))
    (set i (+ i 1)))
  (when (not (and entry output)) (die usage))
  (let [(code warnings) (compile entry opts)]
    (each [_ msg (ipairs warnings)] (io.stderr:write msg "\n"))
    (let [(f err) (io.open output :wb)]
      (when (not f) (die err))
      (let [(ok write-err) (f:write code)
            (closed close-err) (f:close)]
        (when (not (and ok closed)) (die (or write-err close-err)))))))

(if (and (= 1 (length arg)) (or (= (. arg 1) "--help") (= (. arg 1) "-h")))
    (print usage)
    (= (. arg 1) :run)
    (if (not= 2 (length arg)) (do
                                (io.stderr:write usage "\n")
                                (os.exit 2))
        (let [quoted (string.gsub (. arg 2) "'" "'\\''")
              (ok _ status) (os.execute (.. "phase8-run '" quoted "'"))]
          (os.exit (if ok 0 (or status 1)))))
    (let [(ok err) (pcall main arg)]
      (when (not ok) (io.stderr:write (tostring err) "\n") (os.exit 1))))
