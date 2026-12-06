(local {: rewrite : decode} (require :src.literals))
(local {: lex} (require :src.lexer))

(fn test []
  (var warnings 0)
  (local ctx {:warn (fn [t msg]
                      (assert (and (= t.col 3) (msg:find "16.16" 1 true)))
                      (set warnings (+ warnings 1)))
              :fail (fn [t msg]
                      (error (string.format "%s:%d:%d: %s" t.file t.line t.col
                                            msg) 0))})

  (fn token [s]
    (. (lex (.. "\n  " s) :literal.lua) 1))

  (fn lower [s ?neg] (rewrite (token s) ?neg ctx))

  (local heart "\226\153\165")
  (each [_ source (ipairs ["'♥'"
                           "'\\u{2665}'"
                           "\"\\226\\153\\165\""
                           "[=[\r\n♥]=]"])]
    (assert (= heart (decode (token source) ctx)))
    (assert (= "\"\\226\\153\\165\"" (lower source))))
  (assert (= "\"q\\092q\"" (lower "'\\q\\\\q'")))
  (assert (= "\"\\0009\\255\"" (lower "'\\x009\\255'")))
  (each [_ s (ipairs ["'\\xG0'" "'\\u{}'"])]
    (local (ok msg) (pcall lower s))
    (assert (and (not ok) (msg:find "literal.lua:2:3:" 1 true)) msg))
  (each [_ s (ipairs ["0x0.0000ffffffffffff" "0x1.fffffffffffep-17"])]
    (assert (= 0 (tonumber (lower s)))))
  (assert (= (/ 1 65536) (tonumber (lower "0x1p-16"))))
  (assert (= "0.04" (lower "4E-2")))
  (lower "32768" true)
  (lower "0xffffffffffff8000")
  (assert (= warnings 0))
  (lower "0xffffffffffff0000")
  (lower "0xffffffffffff8000" true)
  (assert (= warnings 2)))

test
