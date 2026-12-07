(local {: get-source} (require :src.cartsource))
(local {: lex} (require :src.picolex))
(local {: rewrite} (require :src.picorewrite))

(fn convert [file]
  (local f (io.open file :rb))
  (when (not f) (error (.. file ":1:1: error: cannot read input") 0))
  (local (bytes err) (f:read :a))
  (f:close)
  (when (not bytes) (error (.. file ":1:1: error: " err) 0))
  (local (source line) (get-source bytes file))
  (local (tokens edits) (lex source file line))
  (local output (rewrite source tokens edits))
  (local (chunk syntax-error) (load output (.. "@" file) :t {}))
  (when (not chunk)
    (error (.. file ":1:1: error: invalid converted Lua: " syntax-error) 0))
  (values output []))

{: convert}
