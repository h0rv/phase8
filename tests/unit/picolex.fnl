(local {: lex} (require :src.picolex))
(local file "cart.p8")

(fn words [source expected]
  (let [ts (lex source file)]
    (assert (= (length ts) (+ (length expected) 1)))
    (each [i text (ipairs expected)]
      (assert (= (. ts i :text) text) text))))

(fn rejects [source line col message]
  (let [(ok err) (pcall lex source file 12)
        expected (string.format "%s:%d:%d: error: %s" file line col message)]
    (assert (and (not ok) (= expected (err:sub 1 (length expected)))) source)))

(fn test []
  (words "?a!=b~=c^^d~e\\f" ["?"
                             "a"
                             "~="
                             "b"
                             "~="
                             "c"
                             "~"
                             "d"
                             "~"
                             "e"
                             "//"
                             "f"])
  (let [ops "+= -= *= /= \\= %= ^= ..= &= |= ^^= <<= >>= ... :: .. << >>"]
    (words ops (icollect [op (ops:gmatch "%S+")] op)))
  (words "0xffff 0X8000.0001 0x7fff.ffff 0x10000.8 0x.12345 0b.1 0B1111111111111111.1 0b.00000000000000001 .125 12. 7"
         ["-1"
          "-32767.9999847412109375"
          "32767.9999847412109375"
          "0.5"
          "0.07110595703125"
          "0.5"
          "-0.5"
          "0"
          ".125"
          "12."
          "7"])
  ;; This is the committed forward golden. In particular, there are no spaces
  ;; between its floor-division/XOR operators and their operands.
  (let [f (assert (io.open "tests/fixtures/golden/expected.lua" "rb"))
        text (f:read :a)]
    (f:close)
    (words text ["function"
                 "_init"
                 "("
                 ")"
                 "printh"
                 "("
                 "flr"
                 "("
                 "13.75"
                 ")"
                 "//"
                 "3"
                 "~"
                 "1"
                 ")"
                 "end"]))
  (let [source "\t?!=//[=[ ☃\r\n[=[//\n\\^]=]-- #include\n\r//"
        (ts edits) (lex source file 7)
        expected [[:symbol "?" 2 2 7 2 7 3]
                  [:symbol "~=" 3 4 7 3 7 5]
                  [:string "[=[//\n\\^]=]" 16 26 8 1 9 6]
                  [:eof "" (+ (length source) 1) (length source) 10 3 10 3]]]
    (assert (= (length ts) (length expected)))
    (each [i [kind text a b l c el ec] (ipairs expected)]
      (let [t (. ts i)]
        (assert (and (= t.kind kind) (= t.text text) (= t.file file)
                     (= t.start a) (= t.stop b) (= t.line l) (= t.col c)
                     (= t.end_line el) (= t.end_col ec))
                (.. "span " i))))
    (assert (= (length edits) 2))
    (each [i [a b text] (ipairs [[5 13 "-- [=[ ☃"]
                                 [(- (length source) 1) (length source) "-- "]])]
      (let [edit (. edits i)]
        (assert (and (= edit.first a) (= edit.last b) (= edit.text text))))))
  (let [source "return 3-//[[x\n1"
        (_ [e]) (lex source file)
        patched (.. (source:sub 1 (- e.first 1)) e.text
                    (source:sub (+ e.last 1)))]
    (assert (= ((assert (load patched))) 2)))
  (let [s "'\\x2f\\255\\z \r\n text'"
        long "[[#include abc\n//!=\\^]]"
        quoted "\"#include // ^^ \\\" \\n\""
        (ts edits) (lex (.. "--[=[\n#include abc \\^ //]=]\n" s " " long " "
                            quoted) file)]
    (assert (and (= (length edits) 0) (= (. ts 1 :text) s)
                 (= (. ts 1 :end_line) 4) (= (. ts 2 :text) long)
                 (= (. ts 3 :text) quoted))))
  (words "x=#include\n#include_count=1"
         ["x" "=" "#" "include" "#" "include_count" "=" "1"])
  (rejects "// #include b\r\n  #include missing.p8" 13 3 "unsupported #include")
  (each [_ op (ipairs ["<<>"
                       ">><"
                       ">>>"
                       "<<>="
                       ">><="
                       ">>>="
                       "$"
                       "@"
                       "!"
                       "★"])]
    (rejects (.. "\n a" op) 13 3 "unsupported"))
  (each [_ bad (ipairs ["0x." "0b2" "0b1.2" "1..2" "2e-1" "0x1p4"])]
    (rejects bad 12 1 "malformed or unsupported number"))
  (each [_ esc (ipairs ["^" "#" "+" "*" "-" "|" "q" "u{41}" "x4z"])]
    (rejects (.. "  'a\\" esc "'") 12 5 "unsupported or invalid string escape"))
  (rejects "'\\256'" 12 2 "decimal escape exceeds 255")
  (rejects "\n 'a\n" 13 2 "unfinished string")
  (rejects "--[=[oops" 12 3 "unfinished long comment")
  (rejects "[==x" 12 1 "invalid long string delimiter"))

test
